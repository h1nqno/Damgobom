#!/usr/bin/env python3
"""06-monetization.md의 가정 계산. 실제 API·광고·결제 호출은 하지 않는다."""

import argparse
import json
import math


FX = 1400  # 가정 환율, KRW/USD
RESERVE = 1.20  # 실패·재시도 등 예비비 가정
MAU = 1000
FIXED_KRW = 100000  # 실제 견적이 아닌 월 고정비 시나리오
PRICE_KRW = 6900
VAT = 0.10  # 소비자가에 포함된 VAT 가정
COMMISSION = 0.15  # Small Business 승인 가정
TEXT_INPUT_PRICE = 0.10  # gemini-2.5-flash-lite, USD/1M tokens
TEXT_OUTPUT_PRICE = 0.40
VIDEO_INPUT_PRICE = 0.30  # gemini-3.5-flash-lite, USD/1M tokens
VIDEO_OUTPUT_PRICE = 2.50


def article_usd(count):
    return count * (5000 * TEXT_INPUT_PRICE + 700 * TEXT_OUTPUT_PRICE) / 1_000_000


def video_usd(minutes, jobs, tokens_per_second):
    inputs = minutes * 60 * tokens_per_second + jobs * 500
    outputs = jobs * 700  # 생각 토큰을 포함한 총 청구 출력량 가정
    return (inputs * VIDEO_INPUT_PRICE + outputs * VIDEO_OUTPUT_PRICE) / 1_000_000


def plan_cost(articles, minutes, jobs, tps):
    return (article_usd(articles) + video_usd(minutes, jobs, tps)) * FX * RESERVE


def calculate():
    net = PRICE_KRW / (1 + VAT) * (1 - COMMISSION)
    tables = {}
    tables["작업당 AI 예산"] = [
        {"작업": "기사 1건", "USD": article_usd(1), "KRW": article_usd(1) * FX,
         "20% 포함 KRW": article_usd(1) * FX * RESERVE}
    ]
    for minutes in (10, 30):
        for label, tps in (("low", 100), ("high", 300)):
            usd = video_usd(minutes, 1, tps)
            tables["작업당 AI 예산"].append({"작업": f"영상 {minutes}분 {label}",
                "USD": usd, "KRW": usd * FX, "20% 포함 KRW": usd * FX * RESERVE})
    plans = {"Free 월 한도": (10, 10, 2), "가입 1회 체험": (0, 30, 3),
             "Plus 월 한도": (100, 200, 40)}
    costs = {label: {name: plan_cost(*limits, tps) for name, limits in plans.items()}
             for label, tps in (("low", 100), ("high", 300))}
    tables["한도 전량 사용 AI 예산"] = [
        {"구간": name, "기사 건": limits[0], "영상 분": limits[1], "영상 건": limits[2],
         "low KRW": costs["low"][name], "high KRW": costs["high"][name]}
        for name, limits in plans.items()]
    tables["구독 순정산 가정"] = [
        {"판매가 KRW": price, "수수료 %": commission * 100,
         "순정산 KRW": price / (1 + VAT) * (1 - commission)}
        for price in (4900, 6900) for commission in (0.15, 0.30)]
    tables["광고만으로 Free 원가 충당"] = [
        {"eCPM KRW": ecpm,
         "low 실제 노출 회": math.ceil(costs["low"]["Free 월 한도"] * 1000 / ecpm),
         "high 실제 노출 회": math.ceil(costs["high"]["Free 월 한도"] * 1000 / ecpm)}
        for ecpm in (1000, 3000, 10000)]
    tables["광고만으로 기사50건 영상200분20건 원가 충당"] = [
        {"eCPM KRW": ecpm,
         "low 실제 노출 회": math.ceil(plan_cost(50, 200, 20, 100) * 1000 / ecpm),
         "high 실제 노출 회": math.ceil(plan_cost(50, 200, 20, 300) * 1000 / ecpm)}
        for ecpm in (1000, 3000, 10000)]
    tables["MAU 1000 월 손익"] = []
    for q in (0.03, 0.05, 0.10):
        paid = round(MAU * q)
        row = {"유료 비율 %": q * 100, "유료 명": paid, "무료 명": MAU - paid,
               "순정산 KRW": paid * net}
        for label in ("low", "high"):
            ai = paid * costs[label]["Plus 월 한도"] + (MAU - paid) * costs[label]["Free 월 한도"]
            row[f"{label} AI KRW"] = ai
            row[f"{label} 손익 KRW"] = paid * net - ai - FIXED_KRW
        tables["MAU 1000 월 손익"].append(row)
    tables["손익분기 유료 비율"] = []
    for label in ("low", "high"):
        free = costs[label]["Free 월 한도"]
        denominator = net - costs[label]["Plus 월 한도"] + free
        tables["손익분기 유료 비율"].append({"시나리오": label,
            "고정비 제외 %": free / denominator * 100,
            "월 고정비10만원 포함 %": (free + FIXED_KRW / MAU) / denominator * 100})
    return {"assumptions": {"fx_krw_per_usd": FX, "reserve_multiplier": RESERVE,
            "mau": MAU, "fixed_krw": FIXED_KRW, "price_krw": PRICE_KRW,
            "vat": VAT, "commission": COMMISSION,
            "notice": "일반 영상 유료 요율의 예산 시나리오. 현재 YouTube URL 실청구가 아님."},
            "tables": tables}


def markdown(data):
    def cell(value):
        return f"{value:,.6f}".rstrip("0").rstrip(".") if isinstance(value, float) else str(value)
    sections = [data["assumptions"]["notice"]]
    for title, rows in data["tables"].items():
        columns = list(rows[0])
        lines = [f"## {title}", "", "| " + " | ".join(columns) + " |",
                 "| " + " | ".join(["---"] * len(columns)) + " |"]
        lines += ["| " + " | ".join(cell(row[key]) for key in columns) + " |" for row in rows]
        sections.append("\n".join(lines))
    return "\n\n".join(sections)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--format", choices=("json", "markdown"), default="markdown")
    args = parser.parse_args()
    result = calculate()
    print(json.dumps(result, ensure_ascii=False, indent=2) if args.format == "json" else markdown(result))
