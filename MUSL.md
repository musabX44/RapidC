# RapidC: musl hedefi (`-target musl`)

Programı statik musl ikilisi olarak derler (Ranix gibi statik ikili bekleyen
ortamlar için). Varsayılan hedef `-target gnu` (cc, dinamik glibc) değişmez.

## Gereksinimler
- `musl-gcc` (Debian/Ubuntu: `apt install musl-tools`), ya da `RAPIDC_MUSL_CC` ile başka bir derleyici
- `make` sırasında `musl-gcc` varsa `runtime-musl.o` üretilir (`make MUSL_CC=...` ile değiştirilebilir)

## Kullanım
    rapidc program.rapid -target musl -o program
    make test-musl        # tüm test paketini musl modunda çalıştırır

## Statik kütüphaneler
`link "..."` ve `-l` ile bağlanan her kütüphanenin musl için statik arşivi olmalı.
Eksikse derleme başlamadan açık bir hata verilir. Kontrol, gerçek bir bağlama
denemesiyle yapılır (`-print-file-name` musl dizinlerini bilmediği için kullanılmaz).

| Kütüphane | Musl modu |
|---|---|
| `m`, `pthread` | musl ile birlikte gelir |
| `sqlite3` (ffi/sqlite3.rapid) | statik arşiv gerekir (aşağıda) |
| `curl` (std/net.rapid) | statik arşiv gerekir (aşağıda), TLS için mbedTLS |

### sqlite3 (statik, musl)
    # sqlite3 kaynağını (Ubuntu: apt-get source sqlite3) bir dizine açın
    ./configure --disable-shared --enable-static CC=musl-gcc CFLAGS="-O2 -DSQLITE_THREADSAFE=1"
    make libsqlite3.la
    cp .libs/libsqlite3.a $(dirname $(musl-gcc -print-file-name=libc.a))/   # musl libdir
    # ya da: /usr/lib/x86_64-linux-musl/ (Ubuntu)

### libcurl + mbedTLS (statik, musl)
mbedTLS (3.6.x) musl ile `make lib` + `make install DESTDIR=PREFIX`, sonra:
    CC=musl-gcc CPPFLAGS="-IPREFIX/include" LDFLAGS="-LPREFIX/lib" \
    LIBS="-lmbedtls -lmbedx509 -lmbedcrypto" \
    ./configure --disable-shared --enable-static --with-mbedtls=PREFIX \
      --without-libpsl --without-zlib --without-brotli --without-zstd \
      --without-nghttp2 --without-libidn2 --disable-ldap --disable-docs --disable-manual
    make -C lib libcurl.la
Bağlama modeli yalnızca `link "curl"` aldığı için mbedTLS arşivleri `libcurl.a`
içine `ar -M` ile birleştirilip tek bir arşiv olarak kurulur. Başlıklar (`curl/*.h`)
sistem `/usr/include/curl` altında olmalıdır.

Notlar: mbedTLS için CA sertifikası çalışma zamanında gerekir; bu belgede yalnızca
derleme ve HTTP testi yapılmıştır (HTTPS doğrulaması test edilmedi).
