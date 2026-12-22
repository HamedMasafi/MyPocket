"""Generate conservative SMS rules from a local Parmis pattern export.

Usage: python3 tools/import_parmis_sms_patterns.py /path/to/test.json
Existing hand-written rules are preserved. No message bodies are copied.
"""
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/sms_patterns"
BANKS = {
    "پاسارگاد": "pasargad", "آینده": "ayandeh", "اقتصاد نوین": "eghtesadnovin",
    "شهر": "shahr", "انصار": "ansar", "تجارت": "tejarat", "رفاه کارگران": "refah",
    "سامان": "saman", "سرمایه": "sarmayeh", "سینا": "sina", "صادرات": "saderat",
    "سپه": "sepah", "صنعت و معدن": "sanatomadan", "رسالت": "resalat",
    "قرض الحسنه مهرایران": "mehr", "قوامین": "ghavamin", "مسکن": "maskan",
    "ملت": "mellat", "ملی": "melli", "مهراقتصاد": "mehreghtesad",
    "پارسیان": "parsian", "پست بانک": "postbank", "کارافرین": "karafarin",
    "کشاورزی": "keshavarzi", "آرمان": "arman", "ثامن": "samen",
    "ایران زمین": "iranzamin", "گردشگری": "gardeshgari", "کوثر": "kosar",
    "توسعه تعاون": "tosee_taavon", "خاورمیانه": "khavar", "دی": "day",
    "حکمت ايرانيان": "hekmat", "راسخون": "rasekhoun",
    "موسسه اعتباری توسعه": "tosee_credit", "توسعه صادرات": "tosee",
    "ملل": "melal", "نور": "noor", "بلو بانک": "blu", "ایران کارت": "iran_card",
    "سرزمین هوشمند پاد": "pod", "تجارت الکترونیک پارسیان(تاپ)": "tejarat_top",
    "تعاوني اعتبار": "taavoni", "فردا بانک": "fardabank",
    "کارآفريني اميد": "karafarin_omid", "بانک مرکزي ج.ا.ا": "markazi",
    "صندوق قرض الحسنه": "qard_alhasaneh",
}


def normalize(s):
    return s.replace("ي", "ی").replace("ك", "ک")


def make_rule(t):
    template = normalize(t.get("Template") or "")
    if template.count("[[amount]]") != 1:
        return None
    kind = {0: "expense", 1: "income"}.get(t.get("Type"))
    if kind is None:
        return None
    word = "برداشت" if kind == "expense" else "واریز"
    # A type placeholder or a literal transaction word must be present.
    if "[[tType]]" in template:
        type_token = "[[tType]]"
    elif word in template:
        type_token = word
    else:
        return None
    if template.count(type_token) != 1:
        return None
    type_pos, amount_pos = template.index(type_token), template.index("[[amount]]")
    amount = r"(?<amount>[0-9][0-9,٬]*)(?![0-9,٬/.:])"
    if type_pos < amount_pos:
        # Prefer an explicit amount label. Otherwise require a currency
        # immediately after the amount or adjacency to the type.
        between = template[type_pos + len(type_token):amount_pos]
        if "مبلغ" in between:
            pattern = word + r"[\s\S]*?مبلغ\s*[:：]?\s*" + amount
        elif re.fullmatch(r"[\s:：_+\-]*", between):
            pattern = word + r"\s*[:：]?\s*" + amount
        elif re.match(r"\s*(ریال|تومان)", template[amount_pos + 10:]):
            pattern = word + r"[\s\S]*?" + amount + r"\s*(?:ریال|تومان)"
        else:
            return None
    else:
        before = template[:amount_pos]
        between = template[amount_pos + 10:type_pos]
        if re.search(r"مبلغ\s*[:：]?\s*$", before):
            pattern = r"مبلغ\s*[:：]?\s*" + amount + r"[\s\S]*?" + word
        elif re.fullmatch(r"[\s:：_+\-]*", between):
            pattern = amount + r"\s*[:：]?\s*" + word
        else:
            return None
    # Currency is only inferred when the template omits it. The UI flags
    # these matches for confirmation before transaction entry.
    tail = template[amount_pos + len("[[amount]]"):]
    currency = re.match(r"\s*(ریال|تومان)", tail)
    unit = "toman" if currency and currency.group(1) == "تومان" else "rial"
    rule = {
        "kind": kind, "unit": unit, "requiresHint": True, "pattern": pattern,
        "balancePattern": r"(?:موجودی|مانده(?:\s*حساب)?)\s*[:：]?\s*(-?[0-9,٬]+)",
        "datePattern": r"(\d{4}[./-]\d{1,2}[./-]\d{1,2}|\d{2}/\d{2}/\d{2})",
        "timePattern": r"(\d{1,2}:\d{2})",
    }
    if currency is None:
        rule["unitAssumed"] = True
    return rule


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("source", type=Path)
    args = parser.parse_args()
    banks = json.loads(args.source.read_text())
    if set(b["Name"] for b in banks) != set(BANKS):
        raise SystemExit("Bank names differ from the expected 47-bank export")
    catalog = {}
    report = []
    for bank in banks:
        name, bank_id = bank["Name"], BANKS[bank["Name"]]
        catalog[bank_id] = normalize(name)
        path = OUT / (bank_id + ".json")
        data = json.loads(path.read_text()) if path.exists() else {
            "bankId": bank_id, "bankName": normalize(name), "rules": []}
        data["senderAliases"] = list(dict.fromkeys(
            re.sub(r"[\u200e\u200f\u202a-\u202e\u2066-\u2069]", "", str(x))
            for x in bank.get("Numbers", []) if x))
        clean_name = normalize(name)
        data["messageNames"] = list(dict.fromkeys([
            "بانک " + clean_name, clean_name + " بانک",
            *(["بلوبانک", "بلو بانک"] if bank_id == "blu" else []),
            *(["سرزمین هوشمند پاد"] if bank_id == "pod" else []),
        ]))
        rules = {}
        for template in bank.get("TransactionTypes", []):
            rule = make_rule(template)
            if rule:
                rules[json.dumps(rule, sort_keys=True)] = rule
        if not rules and not data["rules"]:
            # The export lists this bank but supplies no transaction templates.
            # Only accept a known sender and explicit transaction/amount labels.
            for kind, word in (("expense", "برداشت"), ("income", "واریز")):
                rule = {
                    "kind": kind, "unit": "rial", "unitAssumed": True,
                    "requiresHint": True,
                    "pattern": word + r"[\s\S]*?مبلغ\s*[:：]?\s*(?<amount>[0-9][0-9,٬]*)(?![0-9,٬/.:])",
                    "balancePattern": r"(?:موجودی|مانده(?:\s*حساب)?)\s*[:：]?\s*(-?[0-9,٬]+)",
                    "datePattern": r"(\d{4}[./-]\d{1,2}[./-]\d{1,2}|\d{2}/\d{2}/\d{2})",
                    "timePattern": r"(\d{1,2}:\d{2})",
                }
                rules[json.dumps(rule, sort_keys=True)] = rule
        data["generatedRules"] = list(rules.values())
        path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n")
        report.append((name, len(rules)))
    dart = "// Generated by tools/import_parmis_sms_patterns.py.\n"
    dart += "const smsBankNames = <String, String>{\n"
    for bank_id, name in catalog.items():
        dart += "  " + json.dumps(bank_id, ensure_ascii=False) + ": " + json.dumps(name, ensure_ascii=False) + ",\n"
    dart += "};\n"
    (ROOT / "lib/services/sms_bank_catalog.dart").write_text(dart)
    for name, count in report:
        print(f"{name}: {count} generated rules")


if __name__ == "__main__":
    main()
