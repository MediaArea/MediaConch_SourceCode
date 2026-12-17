#!/usr/bin/env python3
#  Copyright (c) MediaArea.net SARL. All Rights Reserved.
#
#  Use of this source code is governed by a BSD-style license that can
#  be found in the License.html file in the root of the source tree.

"""Generate Source/Common/generated/GeneratedCSVVideos.h

Lists of values proposed by the policy editor for each field.

Input:
- Source/Resource/Stream/<StreamKind>.csv: fields to list, with
  "FromStats" (values seen in the stat files) or "FromList" (values in
  column 3, separated by " / ")
- stat files: MediaInfoLib CSV outputs of a set of files, one per stream
  kind (0.csv General, 1.csv Video, 2.csv Audio, 3.csv Text, 4.csv Other,
  5.csv Image, 6.csv Menu), e.g. MediaInfoLib/Temp/RegressionTest/Basic/Ref

Usage:
  python Tools/generate_values_from_stats.py <stat files directory>
"""

import argparse
import csv
import os
import re
import sys

STREAM_KINDS = ["General", "Video", "Audio", "Text", "Other", "Image", "Menu"]

def xml_value(stream_kind, field, value):
    """Value as in the MediaInfo XML output, used by the policies"""
    # Same as MediaInfoLib MediaInfo_Inform.cpp, XML output
    if field.endswith("_Version") and len(value) > 8 and value.startswith("Version "):
        value = value[8:]
        pos = value.find(" / ")
        if pos != -1:
            value = value[:pos]
    if field == "Format_Profile":
        pos = value.find("@")
        if pos != -1 and " / " not in value:
            value = value[:pos]
    if stream_kind == "Audio" and field in ("Format_Profile", "SamplingRate", "Channel(s)", "ChannelPositions", "ChannelLayout"):
        pos = value.find(" / ")
        if pos != -1:
            value = value[:pos]
    return value


def xml_level_tier(value):
    """Format_Level and Format_Tier as in the MediaInfo XML output, from Format_Profile"""
    # Same as MediaInfoLib MediaInfo_Inform.cpp, XML output
    pos = value.find("@")
    if pos == -1 or " / " in value:
        return {}
    more = value[pos + 1:]
    if len(more) >= 2 and more[0] == "L" and more[1].isdigit():
        more = more[1:]
    pos = more.find("@")
    if pos != -1:
        return {"Format_Level": more[:pos], "Format_Tier": more[pos + 1:]}
    return {"Format_Level": more}


def natural_key(value):
    """Numbers sorted by value, text sorted by byte value"""
    key = []
    for part in re.split(r"(\d+)", value):
        if not part:
            continue
        if part.isdigit():
            key.append((0, int(part), ""))
        else:
            key.append((1, 0, part))
    return key


def read_fields(stream_csv):
    """List of (field, method, values) from Source/Resource/Stream/<StreamKind>.csv"""
    fields = []
    with open(stream_csv, encoding="utf-8", newline="") as f:
        for columns in csv.reader(f, delimiter=";"):
            if not columns or not columns[0]:
                continue
            columns += [""] * (4 - len(columns))
            fields.append((columns[0], columns[2], columns[3]))
    return fields


def read_stats(stats_csv, wanted_fields, stream_kind):
    """Count of files per value, for each wanted field"""
    counts = {field: {} for field in wanted_fields}
    csv.field_size_limit(2**31 - 1)
    with open(stats_csv, encoding="utf-8", errors="replace", newline="") as f:
        reader = csv.reader(f, delimiter=";")
        header = next(reader)
        header_positions = {}
        for pos, name in enumerate(header):
            header_positions.setdefault(name, pos)
        positions = {}
        for pos, name in enumerate(header):
            if name in counts and name not in positions:
                positions[name] = pos
        for row in reader:
            if not row:
                continue
            for field, pos in positions.items():
                if pos >= len(row) or not row[pos]:
                    continue
                value = xml_value(stream_kind, field, row[pos])
                if value:
                    counts[field][value] = counts[field].get(value, 0) + 1
            if "Format_Profile" in header_positions and header_positions["Format_Profile"] < len(row):
                for field, value in xml_level_tier(row[header_positions["Format_Profile"]]).items():
                    if field in counts and value:
                        counts[field][value] = counts[field].get(value, 0) + 1
    return counts


def c_string(value):
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def generate(stats_dir, resource_dir):
    values = {}
    for pos, stream_kind in enumerate(STREAM_KINDS):
        fields = read_fields(os.path.join(resource_dir, stream_kind + ".csv"))
        from_stats = [field for field, method, _ in fields if method == "FromStats"]
        counts = read_stats(os.path.join(stats_dir, "%d.csv" % pos), from_stats, stream_kind)
        stream_values = {}
        for field, method, list_values in fields:
            if method == "FromStats":
                field_values = list(counts[field])
                field_values.sort(key=natural_key)
            elif method == "FromList":
                field_values = [v for v in list_values.split(" / ") if v]
            else:
                continue
            if field_values:
                stream_values[field] = field_values
        if stream_values:
            values[stream_kind] = stream_values

    out = []
    out.append("/*  Copyright (c) MediaArea.net SARL. All Rights Reserved.")
    out.append(" *")
    out.append(" *  Use of this source code is governed by a BSD-style license that can")
    out.append(" *  be found in the License.html file in the root of the source tree.")
    out.append(" */")
    out.append("")
    out.append("#ifndef GENERATEDCSVVIDEOS_HPP")
    out.append("#define GENERATEDCSVVIDEOS_HPP")
    out.append("")
    out.append("#include <map>")
    out.append("#include <vector>")
    out.append("#include <string>")
    out.append("")
    out.append("/* This file is generated by Tools/generate_values_from_stats.py, do not modify it without the script. */")
    out.append("int get_generated_values_from_csv(std::map<std::string, std::map<std::string, std::vector<std::string> > >& values)")
    out.append("{")
    for stream_kind in sorted(values):
        out.append("    {")
        out.append("        std::map<std::string, std::vector<std::string> > tmp;")
        for field in sorted(values[stream_kind]):
            out.append("        {")
            out.append("            std::vector<std::string> tmp_vec;")
            for value in values[stream_kind][field]:
                out.append("            tmp_vec.push_back(%s);" % c_string(value))
            out.append("            tmp[%s] = tmp_vec;" % c_string(field))
            out.append("        }")
        out.append("        values[%s] = tmp;" % c_string(stream_kind))
        out.append("    }")
    out.append("    return 0;")
    out.append("}")
    out.append("")
    out.append("#endif // ! GENERATEDCSVVIDEOS_HPP")
    return "\n".join(out) + "\n"


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    parser = argparse.ArgumentParser(description="Generate the lists of values proposed by the policy editor")
    parser.add_argument("stats_dir", help="directory with 0.csv to 6.csv (MediaInfoLib CSV outputs)")
    parser.add_argument("--resource-dir", default=os.path.join(root, "Source", "Resource", "Stream"))
    parser.add_argument("--output", default=os.path.join(root, "Source", "Common", "generated", "GeneratedCSVVideos.h"))
    args = parser.parse_args()

    content = generate(args.stats_dir, args.resource_dir)
    with open(args.output, "w", encoding="utf-8", newline="\n") as f:
        f.write(content)
    return 0


if __name__ == "__main__":
    sys.exit(main())
