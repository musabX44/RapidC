# Rapid! Dil Referansı

Bu belge `rapidc` derleyicisinin güncel durumunu anlatır. Her tam programı
(`fn main` içeren) bu derleyiciyle derleyip doğruladık; örneklerde yazılı çıktılar
gerçek çalıştırmadan alınmıştır. Dile eklenen özelliklerin geçmişi için `README.md`'ye
bakın; FFI ayrıntıları için `FFI-MANUAL.md`, musl hedefi için `MUSL.md`.

Derleme hattı:

```
.rapid → lexer (flex) → parser (bison) → AST → semantic → QBE IL → qbe → cc → ELF64
```

## İçindekiler

1. [Hızlı başlangıç](#1-hızlı-başlangıç)
2. [Sözdizimi temelleri](#2-sözdizimi-temelleri)
3. [Tipler](#3-tipler)
4. [Değişkenler](#4-değişkenler)
5. [Literaller](#5-literaller)
6. [Operatörler](#6-operatörler)
7. [Kontrol akışı](#7-kontrol-akışı)
8. [Fonksiyonlar](#8-fonksiyonlar)
9. [Diziler ve listeler](#9-diziler-ve-listeler)
10. [String'ler](#10-stringler)
11. [Struct'lar](#11-structlar)
12. [Enum'lar](#12-enumlar)
13. [İşaretçiler](#13-işaretçiler)
14. [io:: girdi/çıktı](#14-io-girdiçıktı)
15. [Sistem programlama](#15-sistem-programlama)
16. [Modüller (use)](#16-modüller-use)
17. [FFI](#17-ffi)
18. [Standart kütüphane](#18-standart-kütüphane)
19. [Hata yönetimi](#19-hata-yönetimi)
20. [Derleyici bayrakları ve hedefler](#20-derleyici-bayrakları-ve-hedefler)
21. [Hata mesajları](#21-hata-mesajları)
22. [Bilinen sınırlar](#22-bilinen-sınırlar)

---

## 1. Hızlı başlangıç

Gereksinimler: `flex`, `bison`, `make`, `cc`, ve `qbe` (kaynaktan derlenir; apt'ta yoktur).

```sh
make                              # rapidc ve runtime.o
./rapidc program.rapid -o program
./program
```

En küçük program:

```rapid
fn main() {
    io::out("Merhaba, Rapid!");
}
```

Her programda tam olarak bir `main` olmalıdır (parametresiz, dönüş tipi yok).

---

## 2. Sözdizimi temelleri

- **Yorumlar:** yalnızca satır yorumu `// ...`. `/* ... */` yoktur.
- **Noktalı virgül:** her deyim `;` ile biter. Blok gövdeleri (`{ }`) hariç.
- **Üst düzey öğeler:** `fn`, `efn`, `struct`, `enum`, `use`, `extern fn`, `link`, `shim`. Üst düzeyde `const` ve `var` yoktur; sabitler ve değişkenler yalnızca fonksiyon gövdesinde tanımlanır.
- **Kapsam:** blok (`{ }`) içinde tanımlanan değişken o blok dışında görünmez. `for` ve `for-in`'in başlık değişkeni döngüye özeldir.
- **İç içe tanım yoktur:** fonksiyon, struct veya enum başka bir fonksiyonun içinde tanımlanamaz.
- **Tanımlayıcılar:** `[a-zA-Z_][a-zA-Z0-9_]*`.

Ayrılmış (anahtar) kelimeler:

```
extern link shim efn fn var const return void null true false
int bool string byte char
int8 int16 int32 int64 uint8 uint16 uint32 uint64 float double
struct enum list if else while do for in break continue
switch case default use as private io try catch fail
```

`error::Ad` biçimi hata adlarına aittir. `keyword` yalnızca FFI direktifi olarak
metin genişletmesinde işlenir (bkz. §17).

---

## 3. Tipler

| Tip | Açıklama |
|---|---|
| `int` | 64-bit işaretli tamsayı (varsayılan) |
| `byte` | 8-bit işaretsiz; `char` bunun eş adıdır |
| `int8`, `int16`, `int32`, `int64` | işaretli tamsayılar |
| `uint8`, `uint16`, `uint32`, `uint64` | işaretsiz tamsayılar |
| `float` | 32-bit kayan nokta |
| `double` | 64-bit kayan nokta |
| `bool` | `true` / `false` (`io::out` ile basılınca `1` / `0`) |
| `string` | bayt dizisi (sonu `\0` ile biter) |
| `void` | yalnızca dönüş tipi olarak |
| `list<int>`, `list<byte>` | dinamik, büyüyebilen dizi |
| `T*` | işaretçi |
| `T**` | çift işaretçi (üçlü işaretçi yok) |
| `fn(T1, T2): R` | fonksiyon değeri |
| `struct Ad` / `enum Ad` | kullanıcı tanımlı tipler |
| `!T` | hata dönebilen fonksiyonun dönüş tipi (bkz. §19) |

**Örtük dönüşümler:**
- Tamsayı tipleri (`int`, `byte`, `intN`, `uintN`) birbirleriyle aritmetik, karşılaştırma, atama ve çağrı bağlamlarında örtük uyumludur.
- `float` ve `double` birbirine örtük uyumludur.
- Tamsayı ile kayan nokta arasında **örtük dönüşüm yoktur**. `toDouble`, `toFloat` gibi açık çevirimler kullanılır (bkz. §18).

---

## 4. Değişkenler

```rapid
var isim: tip = ifade;     // başlatılmış
var isim: tip;             // başlatılmamış (sıfır değeri değil, tanımsız)
const AD: tip = ifade;     // sabit: atama, ++ ve -- ile değiştirilemez
```

Tip çıkarımı yoktur; her `var` ve `const` tipini açıkça yazar (`efn` parametreleri hariç, bkz. §8).

```rapid
fn main() {
    var x: int = 10;
    const PI2: double = 6.28;
    x = x + 1;
    io::out(x);    // 11
    io::out(PI2);  // 6.28
}
```

Çıktı:
```
11
6.28
```

---

## 5. Literaller

- **Tamsayı:** `42`, `0`, `1234`. Ondalık ve yalnızca işaretsiz; negatif değerler `-` işleci ile yazılır.
- **Kayan nokta:** `3.14`, `0.5`. Yalnızca `d+.d+` biçiminde; üstel gösterim (`1e3`) ve onaltılık yoktur.
- **String:** `"..."`; kaçış dizileri `\n`, `\t`, `\"`, `\\` (başka kaçış yoktur).
- **Karakter:** `'a'`, `'\n'`, `'\t'`, `'\''`, `'\\'`. Değeri bir `byte`'tır.
- **Bool:** `true`, `false`.
- **Null:** `null`; herhangi bir işaretçi tipine atanabilir.

---

## 6. Operatörler

**Aritmetik:** `+ - * / %`. `%` yalnızca tamsayılarda çalışır. `+` string'leri birleştirir.

**Üs:** `a ^^ b`. C'deki `**` değil; `**p` (çift dereference) ile çakışmasın diye farklı sembol seçildi.

**Karşılaştırma:** `== != < <= > >=`. Tamsayı, kayan nokta, bool, string ve işaretçilerde çalışır. String'ler sözlük sırasıyla (`strcmp`) karşılaştırılır.

**Mantıksal:** `&& || !`. Yalnızca `bool` üzerinde.

**Bit düzeyi:** `& | ^ << >>`. Yalnızca tamsayılarda.

**Atama:** `=` ve bileşik atamalar `+= -= *= /= %= &= |= ^= <<= >>= ^^=`. Hedef bir değişken, dizi elemanı veya alan olabilir.

**Artırma/azaltma:** `x++;` ve `x--;` yalnızca deyim olarak, yalnızca tamsayı değişkenler üzerinde; `const` üzerinde geçersiz.

**Tekli:** `-x` (negatif), `!x` (mantıksal değil), `&x` (adres al), `*x` (dereference).

**Öncelik** (düşükten yükseğe): `catch` < `=` (atama deyimi) < `||` < `&&` < `|` < `^` < `&` < `== != < <= > >=` < `<< >>` < `+ -` < `* / %` < tekli `- ! & * try` < `^^` < indeksleme `[]` < alan erişimi `.`.

```rapid
fn main() {
    var a: int = 7;
    io::out(a % 3);     // 1
    io::out(2 ^^ 10);   // 1024
    io::out(a & 3);     // 3
    io::out(1 << 4);    // 16
}
```

Çıktı:
```
1
1024
3
16
```

---

## 7. Kontrol akışı

```rapid
if (koşul) { ... }
else if (koşul2) { ... }
else { ... }

while (koşul) { ... }

do {
    ...
} while (koşul);             // gövde en az bir kez çalışır

for (var i: int = 0; i < n; i++) { ... }   // üç parça da zorunlu

for (x in xs) { ... }        // dizi ya da list üzerinde

break;      // en içteki döngüden çık
continue;   // sonraki yinelemeye geç
```

- `for`'un başlığı yalnızca `var isim: tip = ifade;` biçiminde bir bildirim olabilir. Adım kısmı `isim = ifade`, `isim++` veya `isim--` olabilir.
- `for-in` gövdesi `x`'i elemanın tipiyle bağlar. `xs` bir `T[]`, `list<int>` veya `list<byte>` olmalıdır.
- `break` ve `continue` yalnızca döngü içinde geçerlidir.

### switch

```rapid
switch (kod) {
    case 1: io::out("bir"); break;
    case 2: io::out("iki"); break;
    default: io::out("diğer");
}
```

- Her `case` gövdesi kendi içinde bitmelidir; `break` yoksa sonraki `case`'e düşülür (C tarzı).
- En fazla bir `default` olabilir.
- `case` değerinin tipi `switch` ifadesiyle uyumlu olmalıdır.

```rapid
fn main() {
    var kod: int = 2;
    switch (kod) {
        case 1: io::out("bir"); break;
        case 2: io::out("iki"); break;
        default: io::out("diğer");
    }
}
```

Çıktı: `iki`

---

## 8. Fonksiyonlar

```rapid
fn ad(p1: tip1, p2: tip2): dönüş_tipi {
    ...
    return ifade;
}
```

- Dönüş tipi yazılmazsa `void` varsayılır; `void` fonksiyonda `return;` (değersiz) kullanılır.
- Fonksiyonlar dosyada herhangi bir sırada tanımlanabilir; doğrudan ve dolaylı özyineleme çalışır.

```rapid
fn fakt(n: int): int {
    if (n <= 1) { return 1; }
    return n * fakt(n - 1);
}

fn main() {
    io::out(fakt(5));   // 120
}
```

### efn: tek ifadeli kısayol

```rapid
efn kare(x: int) => x * x;
efn selam(ad: string) => "Merhaba " + ad;
```

`efn AD(PARAMS) => IFADE;` gövdesi tek bir `return` olan bir `fn`'e dönüşür. Parametre
tipi yazılmazsa `int`, dönüş tipi ifadeden çıkarılır.

```rapid
efn kare(x) => x * x;

fn main() {
    io::out(kare(9));   // 81
}
```

### private

`private fn`, `private efn`, `private struct`, `private enum` yalnızca tanımlı olduğu
dosyada görünür (bkz. §16).

### Fonksiyon değerleri

Parantezsiz bir fonksiyon adı `fn(...)` tipinde bir değerdir. Closure yoktur.

```rapid
fn iki(x: int): int { return x * 2; }

fn uygula(f: fn(int): int, x: int): int {
    return f(x);
}

fn main() {
    io::out(uygula(iki, 21));   // 42
}
```

### Aşırı yükleme (overload)

Aynı ad, farklı parametre tipleriyle birden fazla kez tanımlanabilir:

```rapid
fn goster(x: int): string { return "int"; }
fn goster(x: string): string { return "string"; }

fn main() {
    io::out(goster(5));
    io::out(goster("a"));
}
```

Çıktı:
```
int
string
```

Aynı imza iki kez tanımlanırsa `redeclaration` hatası verilir.

---

## 9. Diziler ve listeler

> **Not:** Sabit boyutlu `int[]` tipi dilde yoktur. Sabit boyutlu bir bellek bloğu için `alloc` ile `int*` kullanın (§13), uzunluğu kendiniz takip edin ya da `std/array.rapid` kütüphanesini kullanın (aşağıda).

### Dinamik liste (`list<int>`, `list<byte>`)

```rapid
fn main() {
    var xs: list<int> = [1, 2, 3];
    push(xs, 4);
    var ys: list<int> = listCopy(xs);
    io::out(len(xs));   // 4
    io::out(ys[3]);     // 4
}
```

- `push(xs, v)` sona ekler; gerekirse kapasiteyi artırır ve `xs`'i günceller.
- `listCopy(xs)` bağımsız bir kopya döndürür.
- `xs[i]` okuma ve yazma çalışır.

### Uzunluk bilgisi taşıyan dizi (`std/array.rapid`)

```rapid
use "std/array.rapid" as array;

fn main() {
    var a: array::Array = array::new(4);
    array::set(a, 0, 10);
    array::set(a, 1, 20);
    io::out(array::get(a, 1));   // 20
    io::out(array::len(a));      // 4
    a = array::push(a, 99);      // gerekirse yeniden ayırır, yeni değeri döndürür
    io::out(array::len(a));      // 5
    array::destroy(a);
}
```

- `Array` bir struct'tır; uzunluk ve kapasite alanlarında saklanır, dolayısıyla fonksiyona geçirildiğinde de kaybolmaz.
- `push` kapasiteyi aşarsa bellek yeniden ayrılabilir; sonucu her zaman `a = array::push(a, x);` biçiminde geri atayın.
- Bellek `array::destroy(a)` ile serbest bırakılır.

---

## 10. String'ler

```rapid
fn main() {
    var s: string = "merhaba";
    var t: string = s + " dünya";
    io::out(t);          // merhaba dünya
    io::out(len(s));     // 7
    io::out(s == "merhaba");   // 1 (karşılaştırma sonucu int: doğru=1, yanlış=0)
    io::out(s[0]);       // m (byte, io::out karakter olarak basar)
}
```

- `+` birleştirir; `== != < <= > >=` karşılaştırır ve `1` ya da `0` döndürür.
- `s[i]` bir `byte` okur; yazma yoktur. `byte` değerini sayı olarak görmek için `int` tipine dönüştürün (`var c: int = s[0];`) ya da `io::out` ile karakter olarak basın.
- `toInt(s)` ve `toString(n)` dönüşüm yapar (bkz. §18).

---

## 11. Struct'lar

```rapid
struct Nokta {
    x: int;
    y: int;
}

fn main() {
    var p: Nokta = Nokta { x: 1, y: 2 };
    p.x = 5;
    io::out(p.x);   // 5
    io::out(p.y);   // 2
}
```

- Alan bildirimleri `;` veya `,` ile ayrılır ve **son alandan sonra da ayraç gerekir**.
- Literalde alan sırası bildirim sırasıyla aynı olmak zorunda değildir.
- Alan erişimi zincirlenebilir (`o.ic.a`); iç içe struct alanları desteklenir.
- Struct değerleri atanabilir (`b = a;`) ve fonksiyona geçirilebilir; atama her zaman değer kopyalar.

---

## 12. Enum'lar

```rapid
enum Renk {
    Kirmizi,
    Yesil,
    Mavi = 10
}

fn main() {
    var c: Renk = Renk::Mavi;
    io::out(toInt(c));                 // 10
    io::out(toInt(Renk::Yesil));       // 1
}
```

- İlk üyenin değeri 0'dır; değer verilmeyen her üye bir öncekinden 1 büyüktür.
- Üye değeri yalnızca negatif olmayan bir tamsayı literali olabilir.
- `toInt(enum_değeri)` tamsayıya çevirir.

---

## 13. İşaretçiler

```rapid
fn main() {
    var x: int = 42;
    var p: int* = &x;
    *p = 100;
    io::out(x);     // 100
    io::out(*p);    // 100
}
```

- `&x` yalnızca tamsayı ve `byte` değişkenlerinin adresini alır; `float`/`double` adresi alınamaz.
- `T*` herhangi bir tipe uygulanabilir (`void*` reddedilir). `T**` de vardır.
- `null` her işaretçi tipine atanabilir ve karşılaştırılabilir.

### Pointer aritmetiği

`T*` ile `int` arasında `+` ve `-`, ve iki işaretçi arasında `-` (eleman sayısı) desteklenir. Adımlar gösterilen tipin boyutuna göre ölçeklenir.

```rapid
fn main() {
    var a: int* = alloc(32);       // 4 int için yer
    a[0] = 10; a[1] = 20; a[2] = 30; a[3] = 40;
    var p: int* = a;
    io::out(*(p + 1));   // 20
    io::out(p[2]);       // 30
    var q: int* = p + 3;
    io::out(q - p);      // 3
    free(a);
}
```

`int - T*` ve işaretçilerle `*`, `/`, `%` kullanılamaz.

### alloc / free

```rapid
fn main() {
    var p: int* = alloc(64);   // 64 bayt, tip atamadan çıkarılır
    *p = 7;
    io::out(*p);               // 7
    free(p);
}
```

---

## 14. io:: girdi/çıktı

```rapid
io::out(x);                       // tek değer, sonunda satır sonu
io::out("ad={} yaş={}", ad, 25);  // "{}" yer tutucuları sırayla doldurulur
var satir: string = io::in();     // stdin'den bir satır (sondaki \n atılır)
```

Dosya işlemleri (ham sistem çağrısı sarmalayıcıları):

```rapid
io::open(yol: string, bayraklar: int, kip: int): int   // fd; hata durumunda negatif
io::read(fd: int, tampon, adet: int): int              // okunan bayt sayısı
io::write(fd: int, tampon, adet: int): int             // yazılan bayt sayısı
io::close(fd: int): int
io::errno(): int                                       // son io:: çağrısının errno'su
```

`tampon` bir `byte*`, `int*` veya `string` olabilir. Bayraklar sabit olarak tanımlı değildir; sayı olarak yazılır (`O_RDONLY=0`, `O_WRONLY=1`, `O_CREAT=64`, `O_TRUNC=512`, `O_APPEND=1024`; birleştirmek için `|`).

```rapid
fn main() {
    var fd: int = io::open("/tmp/rapid-ornek.txt", 577, 420);  // O_WRONLY|O_CREAT|O_TRUNC
    io::write(fd, "merhaba\n", 8);
    io::close(fd);
}
```

---

## 15. Sistem programlama

```rapid
var p: int* = alloc(64);     // bellek ayır
free(p);                     // serbest bırak
var pid: int = syscall(39, 0, 0, 0, 0, 0, 0);   // ham Linux sistem çağrısı (getpid)
```

`syscall` 1 ile 7 arasında tamsayı argüman alır (numara ve en fazla altı argüman).
`alloc`, `free`, `syscall` ve `push` derleyicinin yerleşik isimleridir; yeniden tanımlanamaz.

---

## 16. Modüller (use)

```rapid
use "yardimci.rapid";              // içe aktar
use "yardimci.rapid" as y;         // takma ad altında
```

- `use` kaynak düzeyinde birleştirme yapar; aynı dosya birden fazla kez içe alınsa da bir kez dahil edilir.
- Takma adla içe alınan dosyanın üst düzey isimleri `takma::isim` ile erişilir.
- `private` tanımlar yalnızca kendi dosyasında görünür.
- Yol, kullanan dosyaya göre göreli olarak çözülür.

`yardimci.rapid`:
```rapid
fn topla(a: int, b: int): int { return a + b; }
```

`main.rapid`:
```rapid
use "yardimci.rapid" as y;

fn main() {
    io::out(y::topla(3, 4));   // 7
}
```

---

## 17. FFI

### extern fn: C fonksiyonu bildirimi

```rapid
extern fn strlen(s: string): int;
extern fn printf(fmt: string, ...): int;   // değişken argümanlı
```

Gövdesiz, `;` ile biter; dönüş tipi açıkça yazılır. Yalnızca doğrudan isimle çağrılır.

### link: harici kütüphane

```rapid
link "m";                 // derleme sonunda -lm
extern fn sqrt(x: double): double;
```

### shim: C kaynak dosyası

```rapid
shim "yardim.c";          // rapidc bu C dosyasını derleyip bağlar
```

Güvenlik: `shim` içeren bir dosyayı derlemek, dosyanın işaret ettiği C kodunu derleyip
ikiliye gömer. Bu yüzden `shim` görüldüğünde derleyici `-allow-shim` bayrağı ister:

```sh
rapidc program.rapid -o program -allow-shim
```

### keyword: yeniden adlandırılmış FFI kısayolu

```rapid
keyword mutlak(x: int): int => extern "abs";
```

`keyword AD(...) => extern "csembol" [from "kütüphane"];` derleyici tarafından
`link` + `extern fn` çiftine ve gerekirse bir `efn` sarmalayıcıya açılır.
Standart kütüphane bu mekanizmayla yazılmıştır (bkz. §18).

---

## 18. Standart kütüphane

`std/std.rapid` her programa otomatik dahil edilir (kapatmak için `-nostd`).
Aşağıdaki isimler öneksiz kullanılabilir (`std::` öneki de geçerlidir):

| İsim | Açıklama |
|---|---|
| `len(x)` | string, dizi veya list uzunluğu |
| `listCopy(xs)` | list'in bağımsız kopyası |
| `toInt(x)` | string, double, enum veya int'ten `int` |
| `toString(x)` | int veya byte'tan `string` |
| `toDouble(x)`, `toFloat(x)` | sayı dönüşümleri |
| `lasterr()`, `errname(kod)` | hata yönetimi (bkz. §19) |

Ayrıca `std/` altında ayrı dosyalar var; kullanmak için `use` edilir:
`std/math.rapid` (libm), `std/string.rapid`, `std/error.rapid`, `std/io.rapid`,
`std/array.rapid`, `std/map.rapid`, `std/net.rapid` (libcurl üzerinden HTTP GET).

---

## 19. Hata yönetimi

Hata yönetimi bir istisna mekanizması değildir. Hata dönebilen fonksiyon `!T` ile
işaretlenir; hata dönen çağrının sonucu `try` ya da `catch` ile ele alınmalıdır.

```rapid
fn bol(a: int, b: int): !int {
    if (b == 0) { fail error::Sifir; }
    return a / b;
}

fn iki_kez_bol(a: int, b: int): !int {
    var v: int = try bol(a, b);    // hata varsa bu fonksiyon da hatayla döner
    return v * 2;
}

fn main() {
    io::out(iki_kez_bol(20, 5) catch -1);   // 8
    io::out(bol(1, 0) catch -1);   // -1
    io::out(errname(lasterr()));   // Sifir
}
```

| Yapı | Anlamı |
|---|---|
| `: !T` | fonksiyon `T` ya da hata döner |
| `fail error::Ad;` | bu fonksiyondan `Ad` hatasıyla çık (yalnızca `!T` içinde) |
| `try çağrı` | hata varsa aynı hatayla dön, yoksa değeri ver (yalnızca `!T` içinde) |
| `çağrı catch varsayılan` | hata varsa `varsayılan`ı kullan |
| `lasterr()` | son yakalanan hatanın kodu (yoksa 0) |
| `errname(kod)` | hata kodunun adı |

Kurallar:
- Hata dönebilen bir çağrı yalnızca `try` ya da `catch` ile kullanılabilir. `var x: int = bol(1, 0);` derleme hatasıdır.
- `main` `!T` olamaz; hataları `catch` ile ele almalısınız.
- `catch`'in varsayılan değeri çağrının sonuç tipiyle uyumlu olmalıdır.
- Hata dönebilen fonksiyon fonksiyon değeri olarak alınamaz.
- Hatanın bir yükü (payload) yoktur; yalnızca kod ve ad vardır.

---

## 20. Derleyici bayrakları ve hedefler

```
rapidc program.rapid [-o çıktı] [-l kütüphane] [-obj dosya.o]
                     [-nostd] [-allow-shim] [-target gnu|musl]
```

| Bayrak | Anlamı |
|---|---|
| `-o` | çıktı dosyası |
| `-l` | ek kütüphane (`-lkütüphane`) |
| `-obj` | ek nesne dosyası |
| `-nostd` | `std/std.rapid` otomatik eklenmez |
| `-allow-shim` | `shim` direktiflerine izin verir |
| `-target gnu` | varsayılan; `cc` ile dinamik glibc ikilisi |
| `-target musl` | `musl-gcc -static` ile statik musl ikilisi (bkz. `MUSL.md`) |

`-target musl` için her bağlanan kütüphanenin statik olarak bağlanabilmesi gerekir.
Eksik kütüphane derleme başında açık bir hatayla bildirilir.

---

## 21. Hata mesajları

Sözdizimi hataları `dosya:satır: parse error: mesaj` biçiminde basılır. Parser bir hatadan
sonra bir sonraki `;` ya da `}`'a kadar atlayıp devam eder, böylece birden fazla hata birlikte
raporlanır.

Anlamsal hatalar `dosya:satır: semantic error: mesaj` biçiminde basılır; tüm hatalar
toplanıp sonunda rapor edilir.

---

## 22. Bilinen sınırlar

- Üst düzeyde `const` ve `var` yoktur.
- `/* ... */` yorumu yoktur.
- Kayan nokta: üstel gösterim, onaltılık literal, `%`, `++`/`--`, dizi/list elemanı olarak kullanım
  ve `io::out(fmt, ...)` içinde biçimlendirme yoktur (`io::out(f)` tek argümanla basılır).
- Tamsayı ile kayan nokta arasında örtük dönüşüm yoktur.
- Tamsayı genişlikleri için işaretçi yoktur; yalnızca `int*` ve `byte*`.
- `T***` yoktur; `void*` reddedilir.
- Fonksiyon değerleri closure yakalamaz; `extern fn` fonksiyon değeri olarak alınamaz.
- Yapılar (`struct`) değer olarak `extern fn`'e geçirilirse C ABI uyumu test edilmemiştir.
- Fonksiyon parametresi olarak geçirilen dizinin boyutu bilinmez; `len()` derleme zamanında reddedilir.
- Semantik hata mesajlarında satır numarası yoktur (yalnızca sözdizimi hatalarında var).
