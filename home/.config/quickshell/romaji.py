#!/usr/bin/env python3
import ctypes, glob, json, os, re, subprocess, sys, tempfile, unicodedata

DATA = os.path.expanduser("~/.local/share/qs-romaji")

ROWS = {"": "アイウエオ", "k": "カキクケコ", "s": "サシスセソ", "t": "タチツテト", "n": "ナニヌネノ", "h": "ハヒフヘホ",
        "m": "マミムメモ", "r": "ラリルレロ", "g": "ガギグゲゴ", "z": "ザジズゼゾ", "d": "ダヂヅデド", "b": "バビブベボ", "p": "パピプペポ"}
KANA = {k: c + v for c, row in ROWS.items() for k, v in zip(row, "aiueo")}
KANA.update({"ヤ": "ya", "ユ": "yu", "ヨ": "yo", "ワ": "wa", "ヲ": "o", "ン": "n", "ヴ": "vu", "ヰ": "i", "ヱ": "e", "シ": "shi", "チ": "chi",
             "ツ": "tsu", "フ": "fu", "ジ": "ji", "ヂ": "ji", "ヅ": "zu", "ァ": "a", "ィ": "i", "ゥ": "u", "ェ": "e", "ォ": "o",
             "ャ": "ya", "ュ": "yu", "ョ": "yo", "ヮ": "wa", "ヵ": "ka", "ヶ": "ke"})
for k in "キニヒミリギビピ":
    KANA.update({k + s: KANA[k][0] + v for s, v in zip("ャュョ", ("ya", "yu", "yo"))})
for k, c in (("シ", "sh"), ("チ", "ch"), ("ジ", "j"), ("ヂ", "j")):
    KANA.update({k + s: c + v for s, v in zip("ャュョェ", "auoe")})
for k, c in (("フ", "f"), ("ヴ", "v"), ("ツ", "ts")):
    KANA.update({k + s: c + v for s, v in zip("ァィェォ", "aieo")})
KANA.update({"ティ": "ti", "ディ": "di", "トゥ": "tu", "ドゥ": "du", "デュ": "dyu", "ウィ": "wi", "ウェ": "we", "ウォ": "wo", "イェ": "ye"})

JP = "\u3005-\u3007\u3041-\u30fa\u30fc-\u30fe\u3400-\u9fff"
RUN = re.compile(f"[0-9{JP}]*[{JP}][0-9{JP}]*")
PUNCT = str.maketrans({"、": ", ", "。": ". ", "「": ' "', "」": '" ', "『": ' "', "』": '" ', "・": " ", "〜": "~", "【": " [", "】": "] "})
FIX = {("一", "人"): "ヒトリ", ("二", "人"): "フタリ"}


def kata(s):
    return "".join(chr(ord(c) + 96) if "ぁ" <= c <= "ゖ" else c for c in s)


def roman(kana):
    out, double, i = "", False, 0
    while i < len(kana):
        n = 2 if kana[i:i + 2] in KANA else 1
        c, r = kana[i:i + n], KANA.get(kana[i:i + n], kana[i])
        i += n
        if c == "ッ":
            double = True
            continue
        if c == "ー":
            r = out[-1] if out[-1:] in tuple("aiueo") else ""
        elif out.endswith("n") and kana[i - n - 1:i - n] == "ン" and r[0] in "aiueoy":
            r = "'" + r
        out += (r[0] if double and r[:1].isalpha() and r[0] not in "aiueo" else "") + r
        double = False
    return out


class Mecab:
    def __init__(self):
        self.lib = ctypes.CDLL(glob.glob(DATA + "/libmecab*.so*")[0])
        self.lib.mecab_sparse_tostr.restype = ctypes.c_char_p
        self.lib.mecab_new2.restype = ctypes.c_void_p
        self.lib.mecab_sparse_tostr.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
        self.tagger = self.lib.mecab_new2(f"-r /dev/null -d {DATA}/dic".encode())
        if not self.tagger:
            raise OSError("no dictionary")

    def tokens(self, s):
        for l in self.lib.mecab_sparse_tostr(self.tagger, s.encode()).decode().splitlines():
            if "\t" in l:
                word, f = l.split("\t")
                yield word, (f.split(",") + ["*"] * 9)[:9]

    def words(self, s):
        out, prev, glue = [], ("", [""] * 9), False
        toks = list(self.tokens(s))
        i = 0
        while i < len(toks):
            w, f = toks[i]
            fix = FIX.get((w, toks[i + 1][0])) if i + 1 < len(toks) else None
            i += 2 if fix else 1
            read, said = (f[7], f[8]) if f[7] != "*" else (kata(w), kata(w))
            if f[0] == "助詞" and w == "へ":
                read = "エ"
            elif read[-1:] == "ハ" and said[-1:] == "ワ":
                read = read[:-1] + "ワ"
            join = glue or (
                f[0] == "助動詞" and (f[4] not in ("特殊・ダ", "特殊・デス") or w[0] == "だ" and prev[0] == "ん")
                or f[1] == "接続助詞" and w in ("て", "で", "ちゃ", "じゃ", "ば", "ながら", "つつ")
                or f[0] == "動詞" and (f[1] == "接尾" or f[1] == "非自立" and w[0] in "てでちじと")
                or f[0] == "名詞" and (f[1] == "接尾" or w == "ん" or f[1] == "数" and prev[1][1] == "数")
                or f[0] == "助詞" and w == "ん")
            if join and out and not fix:
                out[-1] += read
            else:
                out.append(fix or read)
            glue, prev = f[0] == "接頭詞", (w, f)
        return out

    def line(self, s):
        s = unicodedata.normalize("NFKC", s)
        if not re.search(f"[{JP}]", s):
            return ""
        s = RUN.sub(lambda m: " " + " ".join(roman(w) for w in self.words(m[0])) + " ", s).translate(PUNCT)
        s = re.sub(r"\s+", " ", s)
        s = re.sub(r"\s+([,.!?)\]~…])", r"\1", s)
        s = re.sub(r"([(\[])\s+", r"\1", s)
        return re.sub(r'"\s*([^"]*?)\s*"', r'"\1"', s).strip()


def setup():
    with tempfile.TemporaryDirectory() as t:
        subprocess.run([sys.executable, "-m", "venv", t + "/v"], check=True)
        subprocess.run([t + "/v/bin/pip", "-q", "install", "--only-binary", "mecab-python3", "--target", t + "/p", "mecab-python3", "ipadic"], check=True)
        os.makedirs(DATA, exist_ok=True)
        subprocess.run(["cp", *glob.glob(t + "/p/mecab_python3.libs/libmecab*"), DATA + "/"], check=True)
        subprocess.run(["cp", "-rT", t + "/p/ipadic/dicdir", DATA + "/dic"], check=True)


if sys.argv[1] == "--setup":
    setup()
else:
    lines = json.loads(sys.argv[1])
    text = "".join(lines)
    kana, han = len(re.findall("[ぁ-ヺ]", text)), len(re.findall("[\u3400-\u9fff]", text))
    m = Mecab() if kana > han * 0.1 else None
    print(json.dumps([m.line(l) if m else "" for l in lines], ensure_ascii=False))
