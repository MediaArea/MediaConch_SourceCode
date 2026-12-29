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

export MAKEOPTS=-j$(($(sysctl -n hw.logicalcpu)+1))

#-----------------------------------------------------------------------
# Cleanup
rm -f "${release_directory}/MediaConch_GUI_${version}_Mac.dmg"

#-----------------------------------------------------------------------
# Build dependencies and MediaConch GUI
pushd "${workspace_directory}"
    ./GUI_Compile.sh --enable-arch-x86_64 --enable-arch-arm64

    binary="${release_directory}/../Project/Qt/MediaConch.app/Contents/MacOS/MediaConch"

    architectures="$(lipo -archs "${binary}")"
    case " ${architectures} " in
        *" x86_64 "*) ;;
        *)
            echo "error: ${binary} has no x86_64 architecture" >&2
            exit 1
            ;;
    esac
    case " ${architectures} " in
        *" arm64 "*) ;;
        *)
            echo "error: ${binary} has no arm64 architecture" >&2
            exit 1
            ;;
    esac
popd

#-----------------------------------------------------------------------
# Package .pkg and .dmg
pushd "${release_directory}/../Project/Mac"
    ./Make_MC_dmg.sh GUI "${version}"
popd

#-----------------------------------------------------------------------
# Copy artifacts
cp -a "${release_directory}/../Project/Mac/MediaConch_GUI_${version}_Mac.dmg" "${release_directory}/"
