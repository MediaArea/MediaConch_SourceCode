/*  Copyright (c) MediaArea.net SARL. All Rights Reserved.
 *
 *  Use of this source code is governed by a BSD-style license that can
 *  be found in the License.html file in the root of the source tree.
 */

//+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
//
// Values renamed by MediaInfoLib
//
// A policy rule testing an old value with "=" or "!=" is checked against the
// old value (reports from older versions of MediaInfoLib) and the new ones:
// "=" becomes "or" of all values, "!=" becomes "and" of all values.
// Shared by the native checker (also used by the web version) and the XSLT
// policies.
//
//+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

//---------------------------------------------------------------------------
#ifndef RenamedValuesH
#define RenamedValuesH
//---------------------------------------------------------------------------

#include <string>
#include <utility>
#include <vector>

//---------------------------------------------------------------------------
namespace MediaConch {

//---------------------------------------------------------------------------
// Fills values with the (field, value) pairs to test instead of the rule
// Returns false (and values is not modified) if the rule is not concerned
inline bool get_renamed_values(const std::string& track_type, const std::string& field, const std::string& ope,
                               const std::string& value, bool has_source,
                               std::vector<std::pair<std::string, std::string> >& values)
{
    if (has_source || (ope != "=" && ope != "!="))
        return false;

    if (track_type == "General" && field == "Format" && value == "MPEG-4")
    {
        // MediaInfoLib 26.12: General Format is the common name of the brand instead of "MPEG-4"
        values.push_back(std::make_pair(std::string("Format"), std::string("MPEG-4")));
        values.push_back(std::make_pair(std::string("Format"), std::string("MP4")));
        values.push_back(std::make_pair(std::string("Format"), std::string("QuickTime")));
        values.push_back(std::make_pair(std::string("Format"), std::string("HEIF")));
        values.push_back(std::make_pair(std::string("Format"), std::string("Motion JPEG 2000")));
        return true;
    }

    if (track_type == "General" && field == "Format_Profile" && value == "QuickTime")
    {
        // MediaInfoLib 26.12: "QuickTime" is no more in General Format_Profile, it is in General Format
        values.push_back(std::make_pair(std::string("Format_Profile"), std::string("QuickTime")));
        values.push_back(std::make_pair(std::string("Format"), std::string("QuickTime")));
        return true;
    }

    return false;
}

} //NameSpace

#endif
