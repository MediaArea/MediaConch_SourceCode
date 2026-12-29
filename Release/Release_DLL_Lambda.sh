#!/bin/bash

##  Copyright (c) MediaArea.net SARL. All Rights Reserved.
 #
 #  Use of this source code is governed by a BSD-style license that can
 #  be found in the License.html file in the root of the source tree.
 ##

# This script is intended to run on a Amazon Linux environment with the following prerequisites:
# Development Tools package group and git, zip, zlib-devel, perl-IPC-Cmd, perl-Time-Piece packages installed

#-----------------------------------------------------------------------
# Helpers
set -e # fail on any error
release_directory="$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")"
version="$(<"${release_directory}/../Project/version.txt")"
arch="$(uname -m)"

openssl_branch="openssl-4.0.3"
curl_branch="curl-8_23_0"

export CXXFLAGS="-fPIC"
export CFLAGS="-fPIC"

export MAKEOPTS="-j$(nproc)"

#-----------------------------------------------------------------------
# Clean
rm -fr "${release_directory}/build"
rm -fr "${release_directory}/output"
rm -fr "${release_directory}/MediaConch_DLL_${version}_Lambda_${arch}"
rm -fr "${release_directory}/MediaConch_DLL_${version}_Lambda_${arch//aarch64/arm64}.zip"

mkdir "${release_directory}/build"
mkdir "${release_directory}/output"
mkdir "${release_directory}/MediaConch_DLL_${version}_Lambda_${arch}"

#-----------------------------------------------------------------------
# Build openssl
pushd "${release_directory}/build"
    git clone --depth=1 https://github.com/openssl/openssl.git -b ${openssl_branch}
    pushd openssl
        # OpenSSL 4.0.3 and 4.1.0 do not close the ARMv9 SVE2 generator's output pipe,
        # so the final labels can be missing when the assembler starts.
        perl -pi -e 's/^ STDOUT or die/close STDOUT or die/' crypto/poly1305/asm/poly1305-armv9-sve2.pl

        ./Configure linux-${arch} no-shared no-docs --prefix="${release_directory}/output" --libdir="${release_directory}/output/lib"
        make install
    popd
popd

#-----------------------------------------------------------------------
# Build curl
pushd "${release_directory}/build"
    git clone --depth=1 https://github.com/curl/curl.git -b ${curl_branch}
    pushd curl
        autoreconf -if
        ./configure --enable-static --disable-shared --with-ssl="${release_directory}/output" --prefix="${release_directory}/output" --libdir="${release_directory}/output/lib"
        make install
    popd
popd

#-----------------------------------------------------------------------
# Build MediaConch dependencies and Library
pushd "${release_directory}/../.."
    PKG_CONFIG_PATH="${release_directory}/output/lib/pkgconfig" ./DLL_Compile.sh --with-libcurl="${release_directory}/output" --without-libevent --without-sqlite --without-jansson
popd

#-----------------------------------------------------------------------
# Package
pushd "${release_directory}/MediaConch_DLL_${version}_Lambda_${arch}"
    mkdir -p lib python/mediaconch
    cp -a "${release_directory}/../Project/GNU/Library/.libs/libmediaconch.so"* lib
    cp "${release_directory}/../Source/Lib/MediaConchLib.py" python/mediaconch/__init__.py
    cp "${release_directory}/../LICENSE" .
    zip --symlinks -r -y "../MediaConch_DLL_${version}_Lambda_${arch//aarch64/arm64}.zip" .
popd
