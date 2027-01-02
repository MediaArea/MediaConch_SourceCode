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

temp_directory="$(mktemp -d)"
trap 'rm -rf -- "${temp_directory}"' EXIT

#-----------------------------------------------------------------------
# Dependencies
pushd "${temp_directory}"
    mkdir deps_raw

    git clone --depth 1 https://github.com/MediaArea/zlib.git deps_raw/zlib
    git clone --depth 1 https://github.com/MediaArea/brotli.git deps_raw/brotli
    git clone --depth 1 https://github.com/MediaArea/libxml2.git deps_raw/libxml2
    git clone --depth 1 https://github.com/MediaArea/libxslt.git deps_raw/libxslt
    git clone --depth 1 https://github.com/MediaArea/jansson.git deps_raw/jansson
    git clone --depth 1 https://github.com/MediaArea/libevent.git deps_raw/libevent

    curl -sL https://www.sqlite.org/2017/sqlite-autoconf-3180000.tar.gz | tar -xz
    mv sqlite-autoconf-3180000 deps_raw/sqlite

    if [ -d "${workspace_directory}/ZenLib" ] ; then
        cp -a "${workspace_directory}/ZenLib" deps_raw/ZenLib
    else
        git clone --depth 1 https://github.com/MediaArea/ZenLib.git deps_raw/ZenLib
    fi
    if [ -d "${workspace_directory}/MediaInfoLib" ] ; then
        cp -a "${workspace_directory}/MediaInfoLib" deps_raw/MediaInfoLib
    else
        git clone --depth 1 https://github.com/MediaArea/MediaInfoLib.git deps_raw/MediaInfoLib
    fi

    # Remove what is not wanted from all dependencies
    for dep in zlib brotli libxml2 libxslt jansson libevent sqlite ZenLib MediaInfoLib ; do
        rm -rf "deps_raw/${dep}/.git"*
    done
    rm -rf deps_raw/ZenLib/debian deps_raw/ZenLib/Project/OBS
    rm -rf deps_raw/MediaInfoLib/debian deps_raw/MediaInfoLib/Project/OBS

    # Brotli: C sources, project files and man pages only
    find deps_raw/brotli -mindepth 1 -maxdepth 1 ! -name c ! -name Project ! -name CMakeLists.txt ! -name LICENSE ! -name README.md ! -name docs ! -name scripts ! -name tests -exec rm -rf {} +
    rm -rf deps_raw/brotli/tests/testdata

    # Unix dependencies (autotools and shared zlib)
    cp -a deps_raw deps_unix
    rm -rf deps_unix/ZenLib/Project/BCB deps_unix/ZenLib/Project/Coverity
    rm -rf deps_unix/ZenLib/Project/MSVC2022 deps_unix/ZenLib/Project/MSVC2026
    rm -rf deps_unix/ZenLib/Source/Doc deps_unix/ZenLib/Source/Example
    rm -rf deps_unix/MediaInfoLib/Project/Solaris
    rm -rf deps_unix/MediaInfoLib/Project/MSCS2008 deps_unix/MediaInfoLib/Project/MSCS2010
    rm -rf deps_unix/MediaInfoLib/Project/MSJS deps_unix/MediaInfoLib/Project/MSVB deps_unix/MediaInfoLib/Project/MSVB2010
    rm -rf deps_unix/MediaInfoLib/Project/MSVC2022 deps_unix/MediaInfoLib/Project/MSVC2026
    rm -rf deps_unix/MediaInfoLib/Project/BCB deps_unix/MediaInfoLib/Project/Coverity deps_unix/MediaInfoLib/Project/Delphi
    rm -rf deps_unix/MediaInfoLib/Project/Java deps_unix/MediaInfoLib/Project/NetBeans deps_unix/MediaInfoLib/Project/PureBasic

    mkdir -p deps_unix/Shared/Project/zlib deps_unix/Shared/Source
    mv deps_unix/MediaInfoLib/Project/zlib/Compile.sh deps_unix/Shared/Project/zlib/
    rm -rf deps_unix/MediaInfoLib/Project/zlib
    cp -a deps_raw/zlib deps_unix/Shared/Source/zlib
    rm -rf deps_unix/zlib

    # Autotools
    for dep in libxml2 libxslt jansson libevent ; do
        pushd "deps_unix/${dep}"
            autoreconf -i -f
        popd
    done

    chmod +x deps_unix/ZenLib/Project/GNU/Library/autogen.sh
    pushd deps_unix/ZenLib/Project/GNU/Library
        ./autogen.sh
    popd

    chmod +x deps_unix/MediaInfoLib/Project/GNU/Library/autogen.sh
    pushd deps_unix/MediaInfoLib/Project/GNU/Library
        ./autogen.sh
    popd
popd

copy_deps() {
    local destination="$1"
    for dep in brotli ZenLib MediaInfoLib Shared libxml2 libxslt jansson libevent sqlite ; do
        cp -a "${temp_directory}/deps_unix/${dep}" "${destination}/"
    done
}

#-----------------------------------------------------------------------
# Source archives
pushd "${temp_directory}"
    cp -a "${release_directory}/.." MediaConch

    # Remove what is not wanted
    rm -rf MediaConch/.cvsignore MediaConch/.git*
    rm -rf MediaConch/Release/source MediaConch/Release/obs

    # Make source archives
    GZIP=-9 tar -cz --owner=root --group=root -f "mediaconch_${version}.tar.gz" MediaConch
    BZIP=-9 tar -cj --owner=root --group=root -f "mediaconch_${version}.tar.bz2" MediaConch
    XZ_OPT=-9e tar -cJ --owner=root --group=root -f "mediaconch_${version}.tar.xz" MediaConch
popd

#-----------------------------------------------------------------------
# Unix CLI archives
pushd "${temp_directory}"
    mkdir MediaConch_CLI_GNU_FromSource
    cp -a "${release_directory}/.." MediaConch_CLI_GNU_FromSource/MediaConch
    copy_deps MediaConch_CLI_GNU_FromSource

    pushd MediaConch_CLI_GNU_FromSource
        # Script preparation
        mv MediaConch/Project/GNU/CLI/AddThisToRoot_CLI_compile.sh CLI_Compile.sh
        chmod +x CLI_Compile.sh
        chmod +x MediaConch/Project/GNU/CLI/autogen.sh
        chmod +x MediaConch/Project/Mac/BR_extension_CLI.sh
        chmod +x MediaConch/Project/Mac/Make_MC_dmg.sh

        pushd MediaConch
            # Remove what is not wanted
            rm -rf .cvsignore .git*
            rm -f History_GUI.txt
            rm -rf Release/source Release/obs
            rm -rf debian
            rm -rf Project/Qt
            rm -rf Project/GNU/GUI Project/GNU/Server Project/GNU/Library
            rm -f Project/GNU/mediaconch.dsc Project/GNU/mediaconch.spec Project/GNU/PKGBUILD
            rm -rf Project/OBS
            rm -rf Project/MSVC2022
            rm -f Project/Mac/*_GUI.sh Project/Mac/*_Server.sh
            rm -rf Source/GUI Source/Install

            # Autotools
            pushd Project/GNU/CLI
                ./autogen.sh
            popd
        popd
    popd

    # Make source archives
    GZIP=-9 tar -cz --owner=root --group=root -f "MediaConch_CLI_${version}_GNU_FromSource.tar.gz" MediaConch_CLI_GNU_FromSource
    BZIP=-9 tar -cj --owner=root --group=root -f "MediaConch_CLI_${version}_GNU_FromSource.tar.bz2" MediaConch_CLI_GNU_FromSource
    XZ_OPT=-9e tar -cJ --owner=root --group=root -f "MediaConch_CLI_${version}_GNU_FromSource.tar.xz" MediaConch_CLI_GNU_FromSource
popd

#-----------------------------------------------------------------------
# Unix Server archives
pushd "${temp_directory}"
    mkdir MediaConch_Server_GNU_FromSource
    cp -a "${release_directory}/.." MediaConch_Server_GNU_FromSource/MediaConch
    copy_deps MediaConch_Server_GNU_FromSource

    pushd MediaConch_Server_GNU_FromSource
        # Script preparation
        mv MediaConch/Project/GNU/Server/AddThisToRoot_Server_compile.sh Server_Compile.sh
        chmod +x Server_Compile.sh
        chmod +x MediaConch/Project/GNU/Server/autogen.sh
        chmod +x MediaConch/Project/Mac/BR_extension_Server.sh
        chmod +x MediaConch/Project/Mac/Make_MC_dmg.sh

        pushd MediaConch
            # Remove what is not wanted
            rm -rf .cvsignore .git*
            rm -f History_GUI.txt
            rm -rf Release/source Release/obs
            rm -rf debian
            rm -rf Project/Qt
            rm -rf Project/GNU/CLI Project/GNU/GUI Project/GNU/Library
            rm -f Project/GNU/mediaconch.dsc Project/GNU/mediaconch.spec Project/GNU/PKGBUILD
            rm -rf Project/OBS
            rm -rf Project/MSVC2022
            rm -f Project/Mac/*_CLI.sh Project/Mac/*_GUI.sh
            rm -rf Source/GUI Source/Install

            # Autotools
            pushd Project/GNU/Server
                ./autogen.sh
            popd
        popd
    popd

    # Make source archives
    GZIP=-9 tar -cz --owner=root --group=root -f "MediaConch_Server_${version}_GNU_FromSource.tar.gz" MediaConch_Server_GNU_FromSource
    BZIP=-9 tar -cj --owner=root --group=root -f "MediaConch_Server_${version}_GNU_FromSource.tar.bz2" MediaConch_Server_GNU_FromSource
    XZ_OPT=-9e tar -cJ --owner=root --group=root -f "MediaConch_Server_${version}_GNU_FromSource.tar.xz" MediaConch_Server_GNU_FromSource
popd

#-----------------------------------------------------------------------
# Unix Library archives
pushd "${temp_directory}"
    mkdir MediaConch_DLL_GNU_FromSource
    cp -a "${release_directory}/.." MediaConch_DLL_GNU_FromSource/MediaConch
    copy_deps MediaConch_DLL_GNU_FromSource

    pushd MediaConch_DLL_GNU_FromSource
        # Script preparation
        mv MediaConch/Project/GNU/Library/AddThisToRoot_DLL_compile.sh DLL_Compile.sh
        chmod +x DLL_Compile.sh
        chmod +x MediaConch/Project/GNU/Library/autogen.sh

        pushd MediaConch
            # Remove what is not wanted
            rm -rf .cvsignore .git*
            rm -f History_GUI.txt
            rm -rf Release/source Release/obs
            rm -rf debian
            rm -rf Project/Qt Project/Mac
            rm -rf Project/GNU/CLI Project/GNU/GUI Project/GNU/Server
            rm -f Project/GNU/mediaconch.dsc Project/GNU/mediaconch.spec Project/GNU/PKGBUILD
            rm -rf Project/OBS
            rm -rf Project/MSVC2022
            rm -rf Project/Flatpak Project/Snap
            rm -rf Source/GUI Source/CLI Source/Install

            # Autotools
            pushd Project/GNU/Library
                ./autogen.sh
            popd
        popd
    popd

    # Make source archives
    GZIP=-9 tar -cz --owner=root --group=root -f "MediaConch_DLL_${version}_GNU_FromSource.tar.gz" MediaConch_DLL_GNU_FromSource
    BZIP=-9 tar -cj --owner=root --group=root -f "MediaConch_DLL_${version}_GNU_FromSource.tar.bz2" MediaConch_DLL_GNU_FromSource
    XZ_OPT=-9e tar -cJ --owner=root --group=root -f "MediaConch_DLL_${version}_GNU_FromSource.tar.xz" MediaConch_DLL_GNU_FromSource
popd

#-----------------------------------------------------------------------
# Unix GUI archives
pushd "${temp_directory}"
    mkdir MediaConch_GUI_GNU_FromSource
    cp -a "${release_directory}/.." MediaConch_GUI_GNU_FromSource/MediaConch
    copy_deps MediaConch_GUI_GNU_FromSource

    pushd MediaConch_GUI_GNU_FromSource
        # Script preparation
        mv MediaConch/Project/GNU/GUI/AddThisToRoot_GUI_compile.sh GUI_Compile.sh
        chmod +x GUI_Compile.sh
        chmod +x MediaConch/Project/Mac/BR_extension_GUI.sh
        chmod +x MediaConch/Project/Mac/Make_MC_dmg.sh
        chmod +x MediaConch/Project/Mac/Make_MC_xcarchive.sh

        pushd MediaConch
            # Remove what is not wanted
            rm -rf .cvsignore .git*
            rm -f History_CLI.txt
            rm -rf Release/source Release/obs
            rm -rf debian
            rm -rf Project/GNU/CLI Project/GNU/Library Project/GNU/Server
            rm -f Project/GNU/mediaconch.dsc Project/GNU/mediaconch.spec Project/GNU/PKGBUILD
            rm -rf Project/OBS
            rm -rf Project/MSVC2022
            rm -f Project/Mac/*_CLI.sh Project/Mac/*_Server.sh
            rm -rf Source/CLI Source/Daemon Source/Install
        popd
    popd

    # Make source archives
    GZIP=-9 tar -cz --owner=root --group=root -f "MediaConch_GUI_${version}_GNU_FromSource.tar.gz" MediaConch_GUI_GNU_FromSource
    BZIP=-9 tar -cj --owner=root --group=root -f "MediaConch_GUI_${version}_GNU_FromSource.tar.bz2" MediaConch_GUI_GNU_FromSource
    XZ_OPT=-9e tar -cJ --owner=root --group=root -f "MediaConch_GUI_${version}_GNU_FromSource.tar.xz" MediaConch_GUI_GNU_FromSource
popd

#-----------------------------------------------------------------------
# All inclusive archive (Windows)
pushd "${temp_directory}"
    mkdir mediaconch_AllInclusive
    cp -a "${release_directory}/.." mediaconch_AllInclusive/MediaConch
    for dep in ZenLib MediaInfoLib brotli zlib libxml2 libxslt jansson libevent ; do
        cp -a "deps_raw/${dep}" mediaconch_AllInclusive/
    done

    pushd mediaconch_AllInclusive
        # Remove what is not wanted
        rm -rf .git* */.git*
        rm -rf MediaConch/.cvsignore
        rm -rf MediaConch/Release/source MediaConch/Release/obs
    popd

    7za a -t7z -mx=9 -bd "mediaconch_${version}_AllInclusive.7z" mediaconch_AllInclusive > /dev/null
popd

#-----------------------------------------------------------------------
# Copy the source packages to the source directory
mkdir "${release_directory}/source"
cp "${temp_directory}/mediaconch_${version}.tar.gz" "${release_directory}/source"
cp "${temp_directory}/mediaconch_${version}.tar.bz2" "${release_directory}/source"
cp "${temp_directory}/mediaconch_${version}.tar.xz" "${release_directory}/source"
cp "${temp_directory}/mediaconch_${version}_AllInclusive.7z" "${release_directory}/source"
cp "${temp_directory}/MediaConch_CLI_${version}_GNU_FromSource.tar.gz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_CLI_${version}_GNU_FromSource.tar.bz2" "${release_directory}/source"
cp "${temp_directory}/MediaConch_CLI_${version}_GNU_FromSource.tar.xz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_Server_${version}_GNU_FromSource.tar.gz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_Server_${version}_GNU_FromSource.tar.bz2" "${release_directory}/source"
cp "${temp_directory}/MediaConch_Server_${version}_GNU_FromSource.tar.xz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_DLL_${version}_GNU_FromSource.tar.gz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_DLL_${version}_GNU_FromSource.tar.bz2" "${release_directory}/source"
cp "${temp_directory}/MediaConch_DLL_${version}_GNU_FromSource.tar.xz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_GUI_${version}_GNU_FromSource.tar.gz" "${release_directory}/source"
cp "${temp_directory}/MediaConch_GUI_${version}_GNU_FromSource.tar.bz2" "${release_directory}/source"
cp "${temp_directory}/MediaConch_GUI_${version}_GNU_FromSource.tar.xz" "${release_directory}/source"
