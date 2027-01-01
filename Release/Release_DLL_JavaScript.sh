#!/bin/bash

##  Copyright (c) MediaArea.net SARL. All Rights Reserved.
 #
 #  Use of this source code is governed by a BSD-style license that can
 #  be found in the License.html file in the root of the source tree.
 ##

set -e # fail on any error

#-----------------------------------------------------------------------
# Setup
release_directory="$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")"
version="$(<"${release_directory}/../Project/version.txt")"

emsdk_version="${EMSDK_VERSION-3.1.34}"

#-----------------------------------------------------------------------
# Clean
rm -fr "${release_directory}/build"
rm -fr "${release_directory}/MediaConch_DLL_JavaScript"
rm -f "${release_directory}/MediaConch_DLL_${version}_JavaScript.zip"

mkdir "${release_directory}/build"
mkdir "${release_directory}/MediaConch_DLL_JavaScript"

#-----------------------------------------------------------------------
# Install emsdk
pushd "${release_directory}/"
    git clone --depth=1 "https://github.com/emscripten-core/emsdk.git" build/emsdk
popd

#-----------------------------------------------------------------------
# Build
pushd "${release_directory}/"
    ./build/emsdk/emsdk install "${emsdk_version}"
    ./build/emsdk/emsdk activate "${emsdk_version}"
    (
        source "${release_directory}/build/emsdk/emsdk_env.sh"
        pushd "${release_directory}/../.."
            CFLAGS="$CFLAGS -Oz -s EMBIND_STD_STRING_IS_UTF8=1"
            CXXFLAGS="$CXXFLAGS -Oz -s EMBIND_STD_STRING_IS_UTF8=1 -fno-exceptions"
            MediaInfoLib_CFLAGS="-s USE_ZLIB=1"
            MediaInfoLib_CXXFLAGS="-I ../../../Source -I ../../../../ZenLib/Source -s USE_ZLIB=1 \
            -DMEDIAINFO_ADVANCED_NO \
            -DMEDIAINFO_MINIMAL_YES \
            -DMEDIAINFO_EXPORT_YES \
            -DMEDIAINFO_SEEK_YES \
            -DMEDIAINFO_READER_NO \
            -DMEDIAINFO_REFERENCES_NO"

            Brotli_Options="--without-brotli"
            if [ -e brotli ]; then
                pushd brotli
                    rm -rf build
                    emcmake cmake -S . -B build -DCMAKE_BUILD_TYPE=MinSizeRel -DBUILD_SHARED_LIBS=OFF -DBROTLI_BUILD_TOOLS=OFF -DBROTLI_DISABLE_TESTS=ON \
                          -DCMAKE_INSTALL_PREFIX="$PWD/build/output" -DCMAKE_INSTALL_LIBDIR=lib
                    cmake --build build --target install
                popd
                if [ -e brotli/build/output/lib/libbrotlidec.a ] ; then
                    # emconfigure replaces PKG_CONFIG_PATH with EM_PKG_CONFIG_PATH
                    EM_PKG_CONFIG_PATH="$PWD/brotli/build/output/lib/pkgconfig"
                    export EM_PKG_CONFIG_PATH
                    Brotli_Options="--with-brotli"
                    Brotli_Libs="$PWD/brotli/build/output/lib/libbrotlidec.a $PWD/brotli/build/output/lib/libbrotlicommon.a"
                else
                    echo Problem while compiling Brotli
                    exit 1
                fi
            fi

            pushd libxml2
                emconfigure ./configure --without-python --without-threads --without-modules --without-iconv --without-ftp --without-http --without-c14n --without-catalog --with-xpath --without-xptr --without-xinclude --without-iconv --without-icu --without-iso8859x --without-zlib --without-lzma --without-mem_debug --without-run_debug --without-regexps --with-tree --without-writer --with-pattern --with-push --without-valid --with-sax1 --without-legacy --with-output --with-schemas --with-schematron --enable-static --disable-shared
                emmake make
            popd

            pushd ZenLib/Project/GNU/Library
                emconfigure ./configure --host=le32-unknown-nacl --disable-unicode --enable-static --disable-shared CFLAGS="$CFLAGS" CXXFLAGS="$CXXFLAGS"
                emmake make
            popd

            pushd MediaInfoLib/Project/GNU/Library
                emconfigure ./configure --host=le32-unknown-nacl --enable-static --disable-shared --disable-dll $Brotli_Options CFLAGS="$CFLAGS $MediaInfoLib_CFLAGS" CXXFLAGS="$CXXFLAGS $MediaInfoLib_CXXFLAGS"
                emmake make

                em++ $CXXFLAGS $MediaInfoLib_CXXFLAGS --bind -c ../../../Source/MediaInfoDLL/MediaInfoJS.cpp -o MediaInfoJS.o

                em++ -s WASM=0 $CXXFLAGS $MediaInfoLib_CXXFLAGS -s TOTAL_MEMORY=134217728 -s NO_FILESYSTEM=1 -s MODULARIZE=1 --closure 0 \
                     --bind MediaInfoJS.o .libs/libmediainfo.a ../../../../ZenLib/Project/GNU/Library/.libs/libzen.a $Brotli_Libs \
                     --post-js ../../../Source/Resource/JavaScript/Post.js \
                     -s EXPORT_NAME="'MediaInfoLib'" \
                     -o MediaInfo.js

                em++ -s WASM=1 $CXXFLAGS $MediaInfoLib_CXXFLAGS -s TOTAL_MEMORY=134217728 -s NO_FILESYSTEM=1 -s MODULARIZE=1 --closure 0 \
                     --bind MediaInfoJS.o .libs/libmediainfo.a ../../../../ZenLib/Project/GNU/Library/.libs/libzen.a $Brotli_Libs \
                     --post-js ../../../Source/Resource/JavaScript/Post.js \
                     -s EXPORT_NAME="'MediaInfoLib'" \
                     -o MediaInfoWasm.js
            popd

            if [ -e 'MediaConch/Source/Checker' ] ; then
                pushd MediaConch/Source/Checker
                    emmake make -f Makefile.emscripten CXXFLAGS="$CXXFLAGS"
                popd
            fi
            if [ -e 'MediaConch/Source/IMSC1' ] ; then
                pushd MediaConch/Source/IMSC1
                    emmake make -f Makefile.emscripten CXXFLAGS="$CXXFLAGS"
                popd
            fi

            cp -a MediaInfoLib/Project/GNU/Library/{MediaInfo.js,MediaInfo.js.mem,MediaInfoWasm.js,MediaInfoWasm.wasm} "${release_directory}/MediaConch_DLL_JavaScript"
            if [ -e 'MediaConch/Source/Checker' ] ; then
                cp -a MediaConch/Source/Checker/{PolicyChecker.js,PolicyCheckerWasm.js,PolicyCheckerWasm.wasm} "${release_directory}/MediaConch_DLL_JavaScript"
            fi
            if [ -e 'MediaConch/Source/IMSC1' ] ; then
                cp -a MediaConch/Source/IMSC1/{IMSC1Plugin.js,IMSC1Plugin.js.mem,IMSC1PluginWasm.js,IMSC1PluginWasm.wasm} "${release_directory}/MediaConch_DLL_JavaScript"
            fi
            cp -a MediaConch/Source/Resource/mediaconch-js/HowToUse.html "${release_directory}/MediaConch_DLL_JavaScript"
            cp -a MediaConch/Source/Resource/mediaconch-js/MediaConch.js "${release_directory}/MediaConch_DLL_JavaScript"
            cp -a MediaConch/Tools/Policies/policyset2policytransform2policyresult.xsl "${release_directory}/MediaConch_DLL_JavaScript/MediaConch-PolicyTransformXml.xsl"
            mkdir -p "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Source/Resource/displays/MediaConchCSV.xsl "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Source/Resource/displays/MediaConchHtml.xsl "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Source/Resource/displays/MediaConchJson.xsl "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Source/Resource/displays/MediaConchSimple.xsl "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Source/Resource/displays/MediaConchTextUnicode.xsl "${release_directory}/MediaConch_DLL_JavaScript/xml"
            cp -a MediaConch/Tools/Policies/sample_policy_1.xml "${release_directory}/MediaConch_DLL_JavaScript/xml/PolicySample1.xml"
            cp -a MediaConch/Tools/Policies/sample_policy_4_mkv_ffv1_digitization.xml "${release_directory}/MediaConch_DLL_JavaScript/xml/PolicySample4.xml"
            cp -a MediaConch/Tools/Policies/sample_policy_6_cavpp_preservation.xml "${release_directory}/MediaConch_DLL_JavaScript/xml/PolicySample6.xml"
            cp -a MediaConch/Tools/Policies/sample_policy_7_memoriav_recommendations.xml "${release_directory}/MediaConch_DLL_JavaScript/xml/PolicySample7.xml"

            echo -e '***\n' > "${release_directory}/MediaConch_DLL_JavaScript/ReadMe.txt"
            echo -e 'Tested on latest versions of Chrome, Firefox and Edge.\n' >> "${release_directory}/MediaConch_DLL_JavaScript/ReadMe.txt"
            echo -e 'Note: with Chrome, you need to put the HTML file on a web server and deliver files with HTTP or HTTPS protocols, or launch Chrome with " --allow-file-access-from-files" argument, due to a security choice from Google ("Cross origin requests are only supported for protocol schemes: http, data, chrome, chrome-extension, https.").\n' >> "${release_directory}/MediaConch_DLL_JavaScript/ReadMe.txt"
            echo -e '***\n' >> "${release_directory}/MediaConch_DLL_JavaScript/ReadMe.txt"
            sed -i $'s/$/\r/' "${release_directory}/MediaConch_DLL_JavaScript/ReadMe.txt"
        popd
    )
popd

#-----------------------------------------------------------------------
# Package
pushd "${release_directory}/"
    zip -q -r "MediaConch_DLL_${version}_JavaScript.zip" "MediaConch_DLL_JavaScript"
popd
