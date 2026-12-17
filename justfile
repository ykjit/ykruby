yk_config := env("YK_CONFIG", "/path/to/yk/bin/yk-config")
yk_profile := env("YK_PROFILE", "release")

build-plain:
    [ -x configure ] || ./autogen.sh
    [ -f build-plain/Makefile ] || (mkdir -p build-plain && cd build-plain && ../configure --disable-install-doc)
    make -C build-plain -j$(nproc) miniruby

build-yk *targets="miniruby":
    #!/bin/sh
    set -e
    yk() { "{{yk_config}}" "{{yk_profile}}" "$@"; }
    yk --cc >/dev/null || { echo "error: can't run yk-config at {{yk_config}}" >&2; exit 1; }
    [ -x configure ] || ./autogen.sh
    mkdir -p build-yk && cd build-yk
    if [ ! -f Makefile ] || [ ../justfile -nt Makefile ]; then
        ../configure \
            CC="$(yk --cc)" CXX="$(yk --cxx)" AR="$(yk --ar)" RANLIB="$(yk --ranlib)" \
            NM="$(dirname "$(yk --cc)")/llvm-nm" \
            cppflags="-DUSE_YK -DOPT_THREADED_CODE=3 -DUSE_TOKEN_THREADED_VM=0 -fvisibility=default $(yk --cppflags)" \
            cflags="$(yk --cflags) -fuse-ld=lld -Wno-unused-command-line-argument" \
            LDSHARED='$(CC) -shared -fuse-ld=lld' \
            TRY_LINK='$(CC) -o conftest $(INCFLAGS) $(CPPFLAGS) $(CFLAGS) $(src) $(LIBPATH) $(LDFLAGS) $(ARCH_FLAG) $(LOCAL_LIBS) $(LIBS) '"$(yk --ldflags --libs)" \
            --disable-yjit --disable-zjit \
            --disable-shared \
            --with-coroutine=pthread --with-setjmp-type=_setjmp \
            ac_cv_sizeof___int128=0 \
            --disable-install-doc
    fi

    make -j"$(nproc)" EXTLDFLAGS="$(yk --ldflags --libs)" {{targets}}

test-plain: build-plain
    make -C build-plain btest

test-yk: (build-yk "check")
