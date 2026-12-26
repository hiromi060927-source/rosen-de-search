"""路線DEサーチの自動テスト（Appleの地図とホットペッパーは偽物に差し替えて動かす）
使い方: python tests/e2e.py index.html
"""
import json, os, re, subprocess, sys, tempfile
from playwright.sync_api import sync_playwright

SRC = sys.argv[1] if len(sys.argv) > 1 else "index.html"
HERE = os.path.dirname(os.path.abspath(__file__))
html = open(SRC, encoding="utf-8").read()
html = html.replace("function loadMK(){", 'function loadMK(){S.key=S.key||"test";', 1)
page_path = os.path.join(tempfile.mkdtemp(), "app.html")
open(page_path, "w", encoding="utf-8").write(html)

HP = {"results": {"shop": [{"id": "J1", "name": "炭火酒場 ひろ", "lat": "34.7215", "lng": "135.4865", "address": "大阪市淀川区十三",
      "genre": {"code": "G001", "name": "居酒屋"}, "budget": {"name": "2001～3000円"}, "open": "月～日: 17:00～翌1:00", "close": "なし",
      "wifi": "あり", "photo": {"mobile": {"l": ""}}, "urls": {"pc": ""}}]}}
fails = []
def check(name, ok, info=""):
    print(("OK  " if ok else "NG  ") + name + ("" if ok else "  " + str(info)))
    if not ok: fails.append(name)

# 1) 言葉の読み解き（2万通り）
nz = re.search(r"const NZ=.*?;\n", html).group(0)
dict_js = re.search(r"const DICT=\{.*?\};", html, re.S).group(0)
pq = html[html.index("function parseQ(raw)"):html.index("let brandStrict=null")]
js = nz + dict_js + "\n" + pq + r"""
let bad=0,none=0;for(const f of process.argv.slice(2)){for(const [q,e] of require(f)){const r=parseQ(q);
  if(!r||!r.kind){none++;continue}const g=r.kind+":"+r.key;if(g!==e&&!(e.startsWith("c:")&&g.startsWith("b:")))bad++}}
console.log(JSON.stringify({bad,none}));"""
jp = os.path.join(tempfile.mkdtemp(), "p.js"); open(jp, "w", encoding="utf-8").write(js)
r = json.loads(subprocess.check_output(["node", jp, os.path.join(HERE, "queries1.json"), os.path.join(HERE, "queries2.json")]))
check("言葉の読み解き 2万通り（読み違い50件未満・読めない10件未満）", r["bad"] < 50 and r["none"] < 10, r)

# 1a) 種類の判定の精度（実在しそうな店名で、出すべき店／出してはいけない店）
hk = html[html.index("function hasKey("):html.index("\n", html.index("return NZ(name).includes(NZ(k))}")) + 1]
cm = html[html.index("function kwHit("):html.index("const DICT=")]
js3 = nz + hk + cm + dict_js + "\n" + pq + r"""
let tp=0,fn=0,fp=0;const bad=[];for(const f of process.argv.slice(2)){for(const [q,v] of Object.entries(require(f))){const r=parseQ(q);let ok;
  if(r&&r.kind==="c"){const c=DICT.cats[r.key];ok=n=>catMatch(n,c)}else if(r&&r.kind==="b"){const b=DICT.brands[r.key];ok=n=>b.kw.some(k=>hasKey(n,k))}else{fn+=v.in.length;continue}
  for(const n of v.in){if(ok(n))tp++;else{fn++;bad.push("×"+q+"→"+n)}}for(const n of v.out)if(ok(n)){fp++;bad.push("混入 "+q+"→"+n)}}}
console.log(JSON.stringify({r:tp/(tp+fn),p:tp/(tp+fp),bad}));"""
jp3 = os.path.join(tempfile.mkdtemp(), "c.js"); open(jp3, "w", encoding="utf-8").write(js3)
r3 = json.loads(subprocess.check_output(["node", jp3, os.path.join(HERE, "precision.json"), os.path.join(HERE, "precision2.json")]))
check("種類の判定：取りこぼし率・混入率とも3%%未満（再現率%.3f／適合率%.3f）" % (r3["r"], r3["p"]), r3["r"] >= 0.97 and r3["p"] >= 0.97, r3["bad"][:5])

# 1b) 営業時間・予算の読み取り
s0 = html.index("const WD="); e0 = html.index("function hpShop(s)")
b0 = html.index("function hpBudget(s)")
js2 = html[b0:html.index("/* 営業時間", b0)] + html[s0:e0] + r"""
const r=[hpHours("月～土: 17:00～翌2:00 日: 17:00～24:00",new Date(2026,11,20)),hpHours("月～土: 17:00～翌2:00 日: 17:00～24:00",new Date(2026,11,23)),
 hpHours("11:00～15:00 （L.O. 14:30）17:00～23:00"),hpHours("24時間営業"),JSON.stringify(hpBudget("1001～1500円")),JSON.stringify(hpBudget("～500円"))];console.log(JSON.stringify(r));"""
jp2 = os.path.join(tempfile.mkdtemp(), "h.js"); open(jp2, "w", encoding="utf-8").write(js2)
r2 = json.loads(subprocess.check_output(["node", jp2]))
check("営業時間：曜日ごとなら今日の分（日曜）", r2[0] == "今日 17:00〜24:00", r2[0])
check("営業時間：曜日ごとなら今日の分（水曜）", r2[1] == "今日 17:00〜翌2:00", r2[1])
check("営業時間：昼と夜の2部", r2[2] == "11:00〜15:00 / 17:00〜23:00", r2[2])
check("営業時間：24時間営業", r2[3] == "24時間営業", r2[3])
check("予算：1001～1500円", r2[4] == '{"lo":1001,"hi":1500}' and r2[5] == '{"lo":0,"hi":500}', r2[4:])

# 2) 画面の動き
with sync_playwright() as p:
    b = p.chromium.launch()
    ctx = b.new_context(viewport={"width": 390, "height": 844}, has_touch=True, geolocation={"latitude": 34.7206, "longitude": 135.4851}, permissions=["geolocation"]); pg = ctx.new_page()
    errs = []; pg.on("pageerror", lambda e: errs.append(str(e)))
    pg.route("https://cdn.apple-mapkit.com/**", lambda r: r.fulfill(path=os.path.join(HERE, "mock-mapkit.js"), content_type="application/javascript"))
    pg.route("**/webservice.recruit.co.jp/**", lambda r: r.fulfill(body=json.dumps(HP, ensure_ascii=False), content_type="application/json", headers={"Access-Control-Allow-Origin": "*"}))
    pg.goto("file://" + page_path); pg.wait_for_timeout(1200)
    check("初回：はじめにの案内が出る", pg.locator("#wel").count() == 1 and "定期の区間" in pg.inner_text("#wel"))
    pg.click("#wNext"); pg.wait_for_timeout(500); pg.click("#wNext"); pg.wait_for_timeout(500)
    check("初回：最後のページは「定期区間を登録する」", pg.inner_text("#wNext") == "定期区間を登録する", pg.inner_text("#wNext"))
    pg.click("#wNext"); pg.wait_for_timeout(700)
    check("初回：案内のあと区間登録の画面", pg.locator("#wel").count() == 0 and pg.locator("#rFrom").count() == 1)
    pg.fill("#rFrom", "十三"); pg.click('#rSug .rsg:has(b:text-is("十三"))'); pg.fill("#rTo", "淡路"); pg.click('#rSug .rsg:has(b:text-is("淡路"))'); pg.wait_for_timeout(300)
    pg.click("#rOk"); pg.wait_for_timeout(200)
    check("区間の登録で種別ボタンが出る", pg.locator('[data-kind="0|特急"]').count() == 1)
    import time
    def plan(a, b):
        if pg.locator("#rAdd").count(): pg.click("#rAdd"); pg.wait_for_timeout(200)
        pg.fill("#rFrom", a); pg.click('#rSug .rsg:has(b:text-is("%s"))' % a); pg.fill("#rTo", b); pg.click('#rSug .rsg:has(b:text-is("%s"))' % b)
        t0 = time.time(); pg.wait_for_selector("#rPrev .rpv", timeout=15000); ms = (time.time() - t0) * 1000
        txt = pg.evaluate('document.getElementById("rPrev").innerText'); return txt, ms
    txt, ms = plan("渋谷", "池袋"); check("全国：渋谷→池袋の経路（%dms）" % ms, ("山手線" in txt or "副都心線" in txt) and ms < 4000, txt[:200].replace("\n"," "))
    txt, ms = plan("名古屋", "栄"); check("全国：名古屋→栄の経路", "東山線" in txt, txt[:200].replace("\n"," "))
    txt, ms = plan("博多", "天神"); check("全国：博多→天神の経路", "空港線" in txt, txt[:120])
    pg.fill("#rFrom", ""); pg.fill("#rTo", ""); pg.click("#ovX"); pg.wait_for_timeout(300)
    pg.click("#lineBtn"); pg.wait_for_timeout(300)
    if pg.locator("#rDone").count(): pg.click("#rDone")
    pg.wait_for_timeout(400)
    def search(q):
        pg.click("#qBtn"); pg.wait_for_timeout(200); pg.fill("#qIn", q); pg.click("#ovGo"); pg.wait_for_timeout(3500)
        for _ in range(4):
            pg.evaluate('document.querySelectorAll("[data-more],[data-unk]").forEach(b=>b.click())'); pg.wait_for_timeout(150)
        return pg.evaluate('document.getElementById("sheet").innerText')
    t = search("古着屋"); check("古着屋：買取店を出さない", "買取" not in t and "セカンドストリート" in t, t[:200])
    t = search("ライフフィット"); check("ライフフィット：他のジムを出さない", "LIFE FIT" in t and "エニタイム" not in t and "カーブス" not in t, t[:200])
    hrefs = pg.evaluate('[...document.querySelectorAll("#sheet a.gb")].map(a=>a.href)')
    check("詳細・マップはGoogleマップに飛ぶ", hrefs and all("google.com/maps" in h for h in hrefs) and any("/dir/" in h and "travelmode=walking" in h for h in hrefs), hrefs[:2])
    t = search("ジム"); check("ジム：いろんなジムが出る", "エニタイム" in t and "カーブス" in t, t[:200])
    check("駅ごとの比較（店が多い駅など）が出る", pg.locator(".sumr button").count() >= 2)
    t = search("焼肉"); check("焼肉：携帯ショップやコンビニを出さない", "ドコモ" not in t and "ファミリーマート" not in t, t[:200])
    t = search("wifiあるカフェ"); check("wifiあるカフェ：チェーンのWi-Fiと分からない店の別枠", "Wi-Fi（チェーン）" in t and "分からない店" in t, t[:300])
    t2 = search("Wi-Fi"); check("「Wi-Fi」だけで探す：Wi-Fiのあるカフェが出る（0件にならない）", "Wi-Fi（チェーン）" in t2 and "見つかりませんでした" not in t2, t2[:300])
    for qq in ["電源", "安い", "個室"]:
        t3 = search(qq); check("「%s」だけで探しても0件の行き止まりにならない" % qq, "crow" in pg.evaluate('document.getElementById("sheet").innerHTML') or "情報がない" in t3, t3[:200])
    pg.click('[data-off="budget"]') if pg.locator('[data-off="budget"]').count() else None; pg.wait_for_timeout(300)
    search("wifiあるカフェ")
    S = json.loads(pg.evaluate('localStorage.getItem("rosen:v1")') or "{}")
    check("言葉から条件（Wi-Fi）が付く", S.get("wifi") is True, S.get("wifi"))
    pg.click('[data-off="wifi"]'); pg.wait_for_timeout(2500)
    S = json.loads(pg.evaluate('localStorage.getItem("rosen:v1")') or "{}")
    check("条件チップの✕で外せる", not S.get("wifi"), S.get("wifi"))
    g = pg.locator("#grab").bounding_box(); x = g["x"] + g["width"] / 2; y = g["y"] + 10
    pg.mouse.move(x, y); pg.mouse.down()
    for i in range(1, 11): pg.mouse.move(x, y - 40 * i); pg.wait_for_timeout(16)
    pg.mouse.up(); pg.wait_for_timeout(500)
    check("一覧を上まで引っぱると全画面", "tall" in pg.evaluate('document.getElementById("sheet").className'))
    pg.click("#condBtn"); pg.wait_for_timeout(300)
    check("条件の画面に決定ボタン", pg.locator("#ovGo").count() == 1)
    # 最寄り駅で行き／帰りを自動判定
    if pg.locator("#ov.on").count(): pg.click("#ovX"); pg.wait_for_timeout(300)
    t = search("ジム")
    first = pg.evaluate('(document.querySelector(".crow .sn")||{}).textContent')
    pressed = pg.evaluate('[...document.querySelectorAll("[data-trip]")].filter(b=>b.getAttribute("aria-pressed")==="true").map(b=>b.textContent).join()')
    check("最寄り駅（十三）の近くにいると「行き」・十三から順", pressed == "行き" and first == "十三" and "自動" in t, (pressed, first))
    ctx.set_geolocation({"latitude": 34.7413, "longitude": 135.5373})
    pg.reload(); pg.wait_for_timeout(1500)
    if pg.locator("#ov.on").count(): pg.click("#ovX"); pg.wait_for_timeout(200)
    t = search("ジム")
    first = pg.evaluate('(document.querySelector(".crow .sn")||{}).textContent')
    pressed = pg.evaluate('[...document.querySelectorAll("[data-trip]")].filter(b=>b.getAttribute("aria-pressed")==="true").map(b=>b.textContent).join()')
    check("最寄り駅から離れていると「帰り」・今いる淡路から順", pressed == "帰り" and first == "淡路", (pressed, first))
    ctx.set_geolocation({"latitude": 34.7206, "longitude": 135.4851}); pg.reload(); pg.wait_for_timeout(1500)
    if pg.locator("#ov.on").count(): pg.click("#ovX"); pg.wait_for_timeout(200)
    # どこでも（路線を入れずに駅のまわり／現在地の近く）
    if pg.locator("#ovX").count() and pg.locator("#ov.on").count(): pg.click("#ovX"); pg.wait_for_timeout(200)
    pg.click('[data-nav="free"]'); pg.wait_for_timeout(400)
    pg.wait_for_timeout(2500)
    check("探す：路線なしで現在地の近くを探す", "現在地の近く" in pg.inner_text("#lpTxt") and pg.locator(".crow").count() > 0, pg.inner_text("#lpTxt"))
    if not pg.locator("#fSt").count(): pg.click("#lineBtn"); pg.wait_for_timeout(300)
    check("探す：場所を選ぶ画面が出る", pg.locator("#fSt").count() == 1)
    pg.fill("#fSt", "十三"); pg.wait_for_timeout(200); pg.click('#fSug .rsg:has(b:text-is("十三"))'); pg.wait_for_timeout(3500)
    check("探す：駅のまわりで探せる", "十三駅のまわり" in pg.inner_text("#lpTxt") and pg.locator(".crow").count() > 0, pg.inner_text("#lpTxt"))
    pg.click('[data-nav="search"]'); pg.wait_for_timeout(3000)
    check("定期区間に戻ると区間が見出しに戻る", "→" in pg.inner_text("#lpTxt"), pg.inner_text("#lpTxt"))
    # 収益化：保存の上限・Plusコード・PR枠
    pg.evaluate('__rds.S.saved=Array.from({length:30},(_,i)=>({id:"x"+i,name:"店"+i,st:"十三",wm:3,url:""}));__rds.save()')
    pg.click('[data-nav="search"]'); pg.wait_for_timeout(300)
    if pg.locator("#ov.on").count(): pg.click("#ovX"); pg.wait_for_timeout(200)
    search("ジム")
    pg.evaluate('__rds.toggleFav(__rds.visible()[0].id)'); pg.wait_for_timeout(300)
    check("無料の保存は30件まで→Plusの案内", "Plus" in pg.inner_text("#ovT") and "30件" in pg.inner_text("#ovB"), pg.inner_text("#ovB")[:80])
    pg.fill("#plIn", "WRONG-CODE"); pg.click("#plGo"); pg.wait_for_timeout(400)
    check("違うPlusコードは通らない", not pg.evaluate("__rds.isPlus()"))
    pg.fill("#plIn", open(os.path.join(HERE, "..", "..", "plus_code.txt")).read().strip() if os.path.exists(os.path.join(HERE, "..", "..", "plus_code.txt")) else "SKIP"); pg.click("#plGo"); pg.wait_for_timeout(400)
    if os.path.exists(os.path.join(HERE, "..", "..", "plus_code.txt")): check("正しいPlusコードで Plus になる", pg.evaluate("__rds.isPlus()"))
    pg.click("#ovX"); pg.wait_for_timeout(200)
    pg.evaluate('__rds.setSponsors([{name:"テストPRジム",la:34.7210,lo:135.4855,tags:["ジム"],copy:"体験無料"}])'); pg.wait_for_timeout(300)
    check("PR枠：検索に合う徒歩圏の店が「PR」付きで先頭", pg.locator(".prc").count() == 1 and "PR" in pg.inner_text(".prc"), pg.evaluate('[__rds.S.ql,__rds.S.q,document.querySelectorAll(".clist").length,document.querySelector("#ov.on")?"ov":"",__rds.S.walk]'))
    check("通り過ぎた駅が二重に出ない", pg.evaluate('[...document.querySelectorAll(".cpass")].filter(x=>x.textContent.startsWith("通り過ぎた駅")).length') <= 1)
    check("ページのエラーなし", not errs, errs[:3])
    b.close()

print("\n失敗: %d 件" % len(fails))
sys.exit(1 if fails else 0)
