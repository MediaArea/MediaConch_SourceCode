#!/bin/bash

##  Copyright (c) MediaArea.net SARL. All Rights Reserved.
 #
 #  Use of this source code is governed by a BSD-style license that can
 #  be found in the License.html file in the root of the source tree.
 ##

set -e # fail on any error

#-----------------------------------------------------------------------
# Usage
usage () {
    echo "Usage: ${0} [--mil-version version] [--zl-version version] version"
    exit 1
}

if [ "${#}" -lt 1 ]; then
    usage
fi

mil_version=""
zl_version=""
version_new=""
while [ "${#}" -gt 0 ]; do
    case "${1}" in
        --mil-version)
            if [ "${#}" -lt 2 ]; then
                echo "Error: --mil-version requires a version"
                exit 1
            fi
            mil_version="${2}"
            shift 2
            ;;
        --zl-version)
            if [ "${#}" -lt 2 ]; then
                echo "Error: --zl-version requires a version"
                exit 1
            fi
            zl_version="${2}"
            shift 2
            ;;
        *)
            if [ -n "${version_new}" ]; then
                echo "Error: too many arguments"
                usage
            fi
            version_new="${1}"
            shift
            ;;
    esac
done

if [ -z "${version_new}" ]; then
    usage
fi

if ! [[ "${version_new}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(\.[0-9]+)?$ ]] ; then
    echo "Error: version must be in the format Major.Minor[.Build[.Patch]]"
    exit 1
fi

if [ -n "${mil_version}" ] && ! [[ "${mil_version}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(\.[0-9]+)?$ ]] ; then
    echo "Error: MediaInfoLib version must be in the format Major.Minor[.Build[.Patch]]"
    exit 1
fi

if [ -n "${zl_version}" ] && ! [[ "${zl_version}" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?(\.[0-9]+)?$ ]] ; then
    echo "Error: ZenLib version must be in the format Major.Minor[.Build[.Patch]]"
    exit 1
fi

#-----------------------------------------------------------------------
# Setup
release_directory="$(realpath -- "$(dirname -- "${BASH_SOURCE[0]}")")"
version_new_major="$(echo "${version_new}" | cut -d. -f1)"
version_new_minor="$(echo "${version_new}" | cut -d. -f2)"
version_new_build="$(echo "${version_new}" | cut -d. -f3)"
version_new_patch="$(echo "${version_new}" | cut -d. -f4)"
version_old="$(<"${release_directory}/../Project/version.txt")"
version_old_major="$(echo "${version_old}" | cut -d. -f1)"
version_old_minor="$(echo "${version_old}" | cut -d. -f2)"
version_old_build="$(echo "${version_old}" | cut -d. -f3)"
version_old_patch="$(echo "${version_old}" | cut -d. -f4)"

#-----------------------------------------------------------------------
# Processing versions with dots
files_dot=(
    "${release_directory}/../Project/version.txt"
    "${release_directory}/../License.html"
    "${release_directory}/../Source/Common/Version.h"
    "${release_directory}/../Project/Mac/Info-ns.plist"
    "${release_directory}/../Project/Mac/Info.plist"
    "${release_directory}/../Source/Install/MediaConch_GUI_Windows.nsi"
)

for file in "${files_dot[@]}" ; do
    sed -i "s/${version_old//./\\.}/${version_new}/g" "${file}"
done

#-----------------------------------------------------------------------
# OBS packaging files (.spec, .dsc, PKGBUILD)
mediaconch_spec="${release_directory}/../Project/OBS/mediaconch.spec"
sed -i "s/%global mediaconch_version\(\s\+\)[0-9.-]\+/%global mediaconch_version\1${version_new}/" "${mediaconch_spec}"

mediaconch_dsc="${release_directory}/../Project/OBS/mediaconch.dsc"
sed -i "s/^Version: [0-9.-]\+/Version: ${version_new}-1/" "${mediaconch_dsc}"
sed -i "s/^DEBTRANSFORM-TAR: mediaconch_[0-9.-]\+\.tar\.xz/DEBTRANSFORM-TAR: mediaconch_${version_new}.tar.xz/" "${mediaconch_dsc}"

mediaconch_pkgbuild="${release_directory}/../Project/OBS/PKGBUILD"
sed -i "s/^pkgver=[0-9.-]\+/pkgver=${version_new}/" "${mediaconch_pkgbuild}"

#-----------------------------------------------------------------------
# Processing AppImage and Snap versions
appimage_recipe="${release_directory}/../Project/AppImage/Recipe.sh"
sed -i "s/^VERSION=[0-9.-]\+/VERSION=${version_new}/" "${appimage_recipe}"

for snapcraft in \
    "${release_directory}/../Project/Snap/mediaconch/snapcraft.yaml" \
    "${release_directory}/../Project/Snap/mediaconch-server/snapcraft.yaml" \
    "${release_directory}/../Project/Snap/mediaconch-gui/snapcraft.yaml"
do
    sed -i "s/^version: '[0-9.-]\+'/version: '${version_new}'/" "${snapcraft}"
done

#-----------------------------------------------------------------------
# Processing configure.ac versions (three components)
for configure_ac in \
    "${release_directory}/../Project/GNU/CLI/configure.ac" \
    "${release_directory}/../Project/GNU/Server/configure.ac"
do
    sed -i "s/${version_old_major}\.${version_old_minor}\.${version_old_build:-0}/${version_new_major}.${version_new_minor}.${version_new_build:-0}/g" "${configure_ac}"
done

library_configure_ac="${release_directory}/../Project/GNU/Library/configure.ac"
sed -i "s|AC_INIT(\[libmediaconch\], \[[0-9.]*\]|AC_INIT([libmediaconch], [${version_new_major}.${version_new_minor}.${version_new_build:-0}]|" "${library_configure_ac}"

#-----------------------------------------------------------------------
# Processing rc version4
files_rc=(
    "${release_directory}/../Project/MSVC2022/CLI/MediaConch_CLI.rc"
    "${release_directory}/../Project/MSVC2022/DLL/MediaConch_DLL.rc"
    "${release_directory}/../Project/MSVC2022/GUI/MediaConch_GUI.rc"
    "${release_directory}/../Project/MSVC2022/Server/MediaConch-Server.rc"
    "${release_directory}/../Project/Qt/MediaConch.rc"
)

for file in "${files_rc[@]}" ; do
    sed -i "s/${version_old_major}\.${version_old_minor}\.${version_old_build:-0}\.${version_old_patch:-0}/${version_new_major}.${version_new_minor}.${version_new_build:-0}.${version_new_patch:-0}/g" "${file}"
done

for file in "${files_rc[@]}" ; do
    sed -i "s/${version_old_major},${version_old_minor},${version_old_build:-0},${version_old_patch:-0}/${version_new_major},${version_new_minor},${version_new_build:-0},${version_new_patch:-0}/g" "${file}"
done

#-----------------------------------------------------------------------
# Processing nsi VERSION4
nsi_file="${release_directory}/../Source/Install/MediaConch_GUI_Windows.nsi"

if [ -n "${version_new_patch}" ] ; then
    sed -i 's/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}[0-9.]*"/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}"/g' "${nsi_file}"
elif [ -n "${version_new_build}" ] ; then
    sed -i 's/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}[0-9.]*"/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}.0"/g' "${nsi_file}"
else
    sed -i 's/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}[0-9.]*"/!define PRODUCT_VERSION4 "${PRODUCT_VERSION}.0.0"/g' "${nsi_file}"
fi

#-----------------------------------------------------------------------
# Update the release entry in metainfo.xml
date_YYYY_MM_DD="$(LC_ALL=C date -u +%Y-%m-%d)"
sed -i "s/<release version=\"[0-9.]*\" date=\"[0-9-]*\" \/>/<release version=\"${version_new}\" date=\"${date_YYYY_MM_DD}\" \/>/" "${release_directory}/../Project/GNU/GUI/mediaconch-gui.metainfo.xml"

#-----------------------------------------------------------------------
# Update changelogs
date_rfc2822="$(LC_ALL=C date -u -R)"
debian_changelog="${release_directory}/../debian/changelog"
cat - <<EOF > "${debian_changelog}.new"
mediaconch (${version_new}-1) stable; urgency=medium

  * Update to version ${version_new}
  * See History.txt for more info

 -- MediaArea CI <info@mediaarea.net>  ${date_rfc2822}

EOF

sed -i "1e cat ${debian_changelog}.new" "${debian_changelog}"
rm -f "${debian_changelog}.new"

date_rpm="$(LC_ALL=C date -u '+%a %b %e %Y' | sed 's/  / /g')"
rpm_changelog="${release_directory}/../Project/OBS/mediaconch.changes"
cat - <<EOF > "${rpm_changelog}.new"
* ${date_rpm} MediaArea CI <info@mediaarea.net> - ${version_new}
- Version ${version_new}
- See History.txt for more info

EOF

sed -i "1e cat ${rpm_changelog}.new" "${rpm_changelog}"
rm -f "${rpm_changelog}.new"

#-----------------------------------------------------------------------
# Update the required MediaInfoLib version
if [ -n "${mil_version}" ] ; then
    sed -i "s/%global libmediainfo_version\(\s\+\)[0-9.-]\+/%global libmediainfo_version\1${mil_version}/" "${mediaconch_spec}"
    sed -i "s/libmediainfo-dev (>= [0-9.-]\+)/libmediainfo-dev (>= ${mil_version})/g" \
        "${mediaconch_dsc}" \
        "${release_directory}/../debian/control"
    sed -i "s/libmediainfo0v5 (>= [0-9.-]\+)/libmediainfo0v5 (>= ${mil_version})/g" \
        "${release_directory}/../debian/control"
    sed -i "s/libmediainfo0 (>= [0-9.-]\+)/libmediainfo0 (>= ${mil_version})/g" \
        "${release_directory}/../debian/control"
    sed -i "s/libmediainfo>=[0-9.-]\+/libmediainfo>=${mil_version}/g" "${mediaconch_pkgbuild}"
fi

#-----------------------------------------------------------------------
# Update the required ZenLib version
if [ -n "${zl_version}" ] ; then
    sed -i "s/%global libzen_version\(\s\+\)[0-9.-]\+/%global libzen_version\1${zl_version}/" "${mediaconch_spec}"
    sed -i "s/libzen-dev (>= [0-9.-]\+)/libzen-dev (>= ${zl_version})/g" \
        "${mediaconch_dsc}" \
        "${release_directory}/../debian/control"
    sed -i "s/libzen0v5 (>= [0-9.-]\+)/libzen0v5 (>= ${zl_version})/g" \
        "${release_directory}/../debian/control"
    sed -i "s/libzen0 (>= [0-9.-]\+)/libzen0 (>= ${zl_version})/g" \
        "${release_directory}/../debian/control"
    sed -i "s/libzen>=[0-9.-]\+/libzen>=${zl_version}/g" "${mediaconch_pkgbuild}"
fi
