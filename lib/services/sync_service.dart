import 'sync_backup.dart';
import '../models/bank_observation.dart';
import '../data/bank_observation_store.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import '../data/account_store.dart';
import '../data/entry_store.dart';
import '../data/family_store.dart';
import '../data/fiscal_store.dart';
import '../models/finance_account.dart';
import '../models/entry.dart';
import '../models/family_member.dart';
import '../models/fiscal_year.dart';
import 'backup_service.dart';
import 'sync_journal.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SyncPeer {
  final String address, name, device, code, dataset;
  final int port;
  const SyncPeer(
      this.address, this.port, this.name, this.device, this.code, this.dataset);
  String get endpoint => '$address:$port';
}

// The local service runs only while the synchronization screen is open.
class SyncService {
  static const discoveryPort = 45781;
  final journal = SyncJournal();
  final peers = <String, SyncPeer>{};
  final changes = StreamController<void>.broadcast();
  HttpServer? server;
  RawDatagramSocket? announcements;
  Timer? timer;
  String code = '';
  String device = '';
  String dataset = '';
  bool applying = false;
  Future<bool> Function(String name, bool join)? approve;
  final seen = <String, DateTime>{};

  Future<Map<String, Json>> snapshot() async {
    await journal.track('accounts',
        (await AccountStore().load()).map((a) => a.toJson()).toList());
    await journal.track('members',
        (await FamilyStore().load()).map((a) => a.toJson()).toList());
    await journal.track(
        'entries', (await EntryStore().load()).map((a) => a.toJson()).toList());
    await journal.track(
        'years', (await FiscalStore().load()).map((a) => a.toJson()).toList());
    await journal.track('observations',
        (await BankObservationStore().load()).map((a) => a.toJson()).toList());
    return journal.read();
  }

  Future<void> start() async {
    device = await journal.identifier(SyncJournal.deviceKey);
    dataset = await journal.identifier(SyncJournal.datasetKey);
    code = (100000 + Random.secure().nextInt(900000)).toString();
    server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
    server!.listen(handle);
    try {
      final socket = await RawDatagramSocket.bind(
          InternetAddress.anyIPv4, discoveryPort,
          reuseAddress: true);
      announcements = socket;
      socket.broadcastEnabled = true;
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final packet = socket.receive();
        if (packet == null) return;
        try {
          final data =
              jsonDecode(utf8.decode(packet.data)) as Map<String, dynamic>;
          if (data['app'] != 'mypocket-sync-1' || data['device'] == device)
            return;
          final id = data['device'] as String;
          final port = data['port'] as int;
          if (port < 1 || port > 65535) return;
          peers[id] = SyncPeer(
              packet.address.address,
              port,
              data['name'] as String,
              id,
              data['code'] as String,
              data['dataset'] as String);
          seen[id] = DateTime.now();
          changes.add(null);
        } catch (_) {}
      });
      void announce() {
        final bytes = utf8.encode(jsonEncode({
          'app': 'mypocket-sync-1',
          'device': device,
          'name': Platform.localHostname,
          'port': server!.port,
          'code': code,
          'dataset': dataset
        }));
        socket.send(bytes, InternetAddress('255.255.255.255'), discoveryPort);
        for (final id in seen.keys.toList()) {
          if (DateTime.now().difference(seen[id]!).inSeconds > 12) {
            peers.remove(id);
            seen.remove(id);
            changes.add(null);
          }
        }
      }

      announce();
      timer = Timer.periodic(const Duration(seconds: 3), (_) => announce());
    } catch (_) {
      // Discovery requires a network that permits local broadcasts.
    }
  }

  Future<void> applyRecords(Map<String, Json> records, String datasetId) async {
    if (applying) throw StateError('Synchronization is busy');
    applying = true;
    try {
      List<T> rows<T>(String collection, T Function(Json) parse) {
        final prefix = '$collection/';
        final result = <T>[];
        for (final e
            in records.entries.where((e) => e.key.startsWith(prefix))) {
          final value = e.value['value'];
          if (value == null) continue;
          final row = Map<String, dynamic>.from(value as Map);
          if (row['id'] != e.key.substring(prefix.length))
            throw const FormatException('Invalid ID');
          result.add(parse(row));
        }
        return result;
      }

      final accounts = rows('accounts', FinanceAccount.fromJson);
      final ids = accounts.map((a) => a.id).toSet();
      if (!accountRoots.every((a) => ids.contains(a.id)) ||
          accounts
              .any((a) => a.parentId != null && !ids.contains(a.parentId))) {
        throw const FormatException('Invalid account tree');
      }
      await SyncBackup().save();
      await BackupService().replace(
          accounts,
          rows('members', FamilyMember.fromJson),
          rows('entries', Entry.fromJson),
          years: rows('years', FiscalYear.fromJson),
          observations: rows('observations', BankObservation.fromJson));
      await journal.write(records);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(SyncJournal.datasetKey, datasetId);
      dataset = datasetId;
    } finally {
      applying = false;
    }
  }

  Future<void> handle(HttpRequest request) async {
    try {
      if (request.method != 'POST' || request.uri.path != '/sync') {
        request.response.statusCode = 404;
        return;
      }
      final body = jsonDecode(await utf8.decoder.bind(request).join())
          as Map<String, dynamic>;
      if (body['code'] != code) {
        request.response.statusCode = 403;
        return;
      }
      final confirm = approve;
      if (confirm == null ||
          !await confirm(
              body['name'] as String? ?? 'دستگاه', body['join'] == true)) {
        request.response.statusCode = 403;
        return;
      }
      final local = await snapshot();
      if (body['join'] == true) {
        final merged =
            SyncJournal.mergeIndependent(local, decodeRecords(body['records']));
        await applyRecords(merged, dataset);
        request.response
            .write(jsonEncode({'dataset': dataset, 'records': merged}));
      } else {
        if (body['dataset'] != dataset) {
          request.response.statusCode = 409;
          return;
        }
        final incoming = decodeRecords(body['records']);
        final merged = SyncJournal.merge(local, incoming);
        await applyRecords(merged, dataset);
        request.response
            .write(jsonEncode({'dataset': dataset, 'records': merged}));
      }
    } catch (_) {
      request.response.statusCode = 400;
    } finally {
      await request.response.close();
    }
  }

  Map<String, Json> decodeRecords(Object? raw) => (raw as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, Map<String, dynamic>.from(v as Map)));

  Future<void> sync(String address, int port, String pairingCode,
      {bool join = false}) async {
    final local = await snapshot();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.postUrl(
          Uri(scheme: 'http', host: address, port: port, path: '/sync'));
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode({
        'code': pairingCode,
        'name': Platform.localHostname,
        'dataset': dataset,
        'join': join,
        'records': local
      }));
      final response =
          await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode == 409)
        throw StateError(
            'دو دستگاه داده مشترک ندارند. برای شروع، پیوستن را انتخاب کنید.');
      if (response.statusCode != 200)
        throw StateError('اتصال یا کد همگام‌سازی معتبر نیست.');
      final body = jsonDecode(await utf8.decoder.bind(response).join())
          as Map<String, dynamic>;
      final remote = decodeRecords(body['records']);
      await applyRecords(
          join
              ? SyncJournal.mergeIndependent(local, remote)
              : SyncJournal.merge(local, remote),
          body['dataset'] as String);
    } finally {
      client.close(force: true);
    }
  }

  Future<void> stop() async {
    timer?.cancel();
    announcements?.close();
    await server?.close(force: true);
    await changes.close();
  }
}
