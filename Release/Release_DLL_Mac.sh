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
workspace_directory="$(realpath -- "${release_directory}/../..")"
version="$(<"${release_directory}/../Project/version.txt")"

artifact="MediaConch_DLL_${version}_Mac_x86_64+arm64"

export MAKEOPTS=-j$(($(sysctl -n hw.logicalcpu)+1))

#-----------------------------------------------------------------------
# Cleanup
rm -f "${release_directory}/${artifact}.tar.bz2"
rm -f "${release_directory}/${artifact}.tar.xz"

temp_directory="$(mktemp -d)"
trap 'rm -rf -- "${temp_directory}"' EXIT

#-----------------------------------------------------------------------
# Build dependencies and MediaConch Library
pushd "${workspace_directory}"
    ./DLL_Compile.sh --enable-arch-x86_64 --enable-arch-arm64

    dylib="${release_directory}/../Project/GNU/Library/.libs/libmediaconch.0.dylib"

    architectures="$(lipo -archs "${dylib}")"
    case " ${architectures} " in
        *" x86_64 "*) ;;
        *)
            echo "error: ${dylib} has no x86_64 architecture" >&2
            exit 1
            ;;
    esac
    case " ${architectures} " in
        *" arm64 "*) ;;
        *)
            echo "error: ${dylib} has no arm64 architecture" >&2
            exit 1
            ;;
    esac
popd

#-----------------------------------------------------------------------
# Package
pushd "${temp_directory}"
    mkdir MediaConch
    cp "${dylib}" MediaConch/libmediaconch.0.dylib

    pushd MediaConch
        ln -s libmediaconch.0.dylib libmediaconch.dylib
        if [ -n "${MACOS_CODESIGN_IDENTITY}" ] ; then
            codesign --force --options runtime --timestamp --sign "Developer ID Application: ${MACOS_CODESIGN_IDENTITY}" libmediaconch.0.dylib
        fi

        mkdir Developers
        cp "${release_directory}/../Source/Lib/MediaConchDLL.h" Developers/
        cp "${release_directory}/../Source/Lib/MediaConchLib.py" Developers/
    popd

    cp "${release_directory}/../License.html" MediaConch/
    cp "${release_directory}/../History_CLI.txt" MediaConch/History.txt
    cp "${release_directory}/../Release/ReadMe_CLI_Mac.txt" MediaConch/ReadMe.txt

    BZIP=-9 tar -cjf "${release_directory}/${artifact}.tar.bz2" MediaConch
    XZ_OPT=-9e tar -cJf "${release_directory}/${artifact}.tar.xz" MediaConch
popd
