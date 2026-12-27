#ifndef PSP_XLS_PARSER_HOST_TEST
#include <jni.h>
#endif

#include <algorithm>
#include <cctype>
#include <string>
#include <vector>

namespace {

void append_utf8(std::string& out, unsigned int codepoint) {
    if (codepoint <= 0x7f) {
        out.push_back(static_cast<char>(codepoint));
    } else if (codepoint <= 0x7ff) {
        out.push_back(static_cast<char>(0xc0 | (codepoint >> 6)));
        out.push_back(static_cast<char>(0x80 | (codepoint & 0x3f)));
    } else if (codepoint <= 0xffff) {
        out.push_back(static_cast<char>(0xe0 | (codepoint >> 12)));
        out.push_back(static_cast<char>(0x80 | ((codepoint >> 6) & 0x3f)));
        out.push_back(static_cast<char>(0x80 | (codepoint & 0x3f)));
    } else {
        out.push_back(static_cast<char>(0xf0 | (codepoint >> 18)));
        out.push_back(static_cast<char>(0x80 | ((codepoint >> 12) & 0x3f)));
        out.push_back(static_cast<char>(0x80 | ((codepoint >> 6) & 0x3f)));
        out.push_back(static_cast<char>(0x80 | (codepoint & 0x3f)));
    }
}

std::string decode_entities(const std::string& input) {
    std::string out;
    out.reserve(input.size());
    for (size_t i = 0; i < input.size();) {
        if (input[i] != '&') {
            out.push_back(input[i++]);
            continue;
        }
        const size_t end = input.find(';', i + 1);
        if (end == std::string::npos || end - i > 12) {
            out.push_back(input[i++]);
            continue;
        }
        const std::string entity = input.substr(i + 1, end - i - 1);
        if (entity == "amp") out.push_back('&');
        else if (entity == "lt") out.push_back('<');
        else if (entity == "gt") out.push_back('>');
        else if (entity == "quot") out.push_back('"');
        else if (entity == "apos" || entity == "#39") out.push_back('\'');
        else if (entity == "nbsp") out.push_back(' ');
        else if (!entity.empty() && entity[0] == '#') {
            try {
                size_t used = 0;
                int base = 10;
                size_t offset = 1;
                if (entity.size() > 2 && (entity[1] == 'x' || entity[1] == 'X')) {
                    base = 16;
                    offset = 2;
                }
                const unsigned long code = std::stoul(entity.substr(offset), &used, base);
                const bool valid_scalar = code <= 0x10ffff &&
                    !(code >= 0xd800 && code <= 0xdfff);
                if (used != entity.size() - offset || !valid_scalar ||
                    (entity.size() == offset)) {
                    out.append(input, i, end - i + 1);
                } else {
                    append_utf8(out, static_cast<unsigned int>(code));
                }
            } catch (...) {
                out.append(input, i, end - i + 1);
            }
        } else {
            out.append(input, i, end - i + 1);
        }
        i = end + 1;
    }
    return out;
}

std::string strip_tags(const std::string& input) {
    std::string out;
    bool in_tag = false;
    std::string tag;
    for (char ch : input) {
        if (ch == '<') {
            in_tag = true;
            tag.clear();
            continue;
        }
        if (ch == '>' && in_tag) {
            std::string name = tag;
            for (char& value : name) {
                value = static_cast<char>(
                    std::tolower(static_cast<unsigned char>(value)));
            }
            // Preserve boundaries where HTML layout tags separate visible text.
            if (name.rfind("br", 0) == 0 || name.rfind("/div", 0) == 0 ||
                name.rfind("/p", 0) == 0 || name.rfind("/li", 0) == 0 ||
                name.rfind("/tr", 0) == 0) {
                out.push_back(' ');
            }
            in_tag = false;
            continue;
        }
        if (in_tag) {
            if (tag.size() < 16) tag.push_back(ch);
        } else {
            out.push_back(ch);
        }
    }
    return decode_entities(out);
}

std::string trim(std::string value) {
    size_t first = 0;
    while (first < value.size() &&
           std::isspace(static_cast<unsigned char>(value[first]))) ++first;
    size_t last = value.size();
    while (last > first &&
           std::isspace(static_cast<unsigned char>(value[last - 1]))) --last;
    return value.substr(first, last - first);
}

std::string lower(std::string value) {
    for (char& ch : value) ch = static_cast<char>(
        std::tolower(static_cast<unsigned char>(ch)));
    return value;
}

std::string normalize_whitespace(const std::string& value) {
    std::string out;
    bool pending_space = false;
    for (unsigned char ch : value) {
        if (std::isspace(ch)) {
            pending_space = !out.empty();
        } else {
            if (pending_space) out.push_back(' ');
            out.push_back(static_cast<char>(ch));
            pending_space = false;
        }
    }
    return out;
}

std::string normalized_header(const std::string& value) {
    return lower(normalize_whitespace(value));
}

std::string json_quote(const std::string& value) {
    static const char hex[] = "0123456789abcdef";
    std::string out = "\"";
    const auto append_escape = [&out](unsigned int codepoint) {
        static const char digits[] = "0123456789abcdef";
        const auto append_unit = [&out](unsigned int unit) {
            out += "\\u";
            out.push_back(digits[(unit >> 12) & 15]);
            out.push_back(digits[(unit >> 8) & 15]);
            out.push_back(digits[(unit >> 4) & 15]);
            out.push_back(digits[unit & 15]);
        };
        if (codepoint <= 0xffff) {
            append_unit(codepoint);
        } else {
            codepoint -= 0x10000;
            append_unit(0xd800 + (codepoint >> 10));
            append_unit(0xdc00 + (codepoint & 0x3ff));
        }
    };

    // JNI NewStringUTF expects Modified UTF-8, not arbitrary UTF-8. Emit
    // non-ASCII input as JSON Unicode escapes so the returned JSON is ASCII
    // and Dart reconstructs Hindi and other Unicode text without corruption.
    for (size_t i = 0; i < value.size();) {
        const unsigned char first = static_cast<unsigned char>(value[i]);
        if (first < 0x80) {
            switch (first) {
                case '"': out += "\\\""; break;
                case '\\': out += "\\\\"; break;
                case '\b': out += "\\b"; break;
                case '\f': out += "\\f"; break;
                case '\n': out += "\\n"; break;
                case '\r': out += "\\r"; break;
                case '\t': out += "\\t"; break;
                default:
                    if (first < 0x20) {
                        out += "\\u00";
                        out.push_back(hex[first >> 4]);
                        out.push_back(hex[first & 15]);
                    } else {
                        out.push_back(static_cast<char>(first));
                    }
            }
            ++i;
            continue;
        }

        unsigned int codepoint = 0;
        size_t count = 0;
        if (first >= 0xc2 && first <= 0xdf) {
            codepoint = first & 0x1f;
            count = 2;
        } else if (first >= 0xe0 && first <= 0xef) {
            codepoint = first & 0x0f;
            count = 3;
        } else if (first >= 0xf0 && first <= 0xf4) {
            codepoint = first & 0x07;
            count = 4;
        }

        bool valid = count != 0 && i + count <= value.size();
        for (size_t j = 1; valid && j < count; ++j) {
            const unsigned char continuation =
                static_cast<unsigned char>(value[i + j]);
            if ((continuation & 0xc0) != 0x80) {
                valid = false;
            } else {
                codepoint = (codepoint << 6) | (continuation & 0x3f);
            }
        }
        if (valid) {
            valid = !((count == 3 && codepoint < 0x800) ||
                      (count == 4 && codepoint < 0x10000) ||
                      (codepoint >= 0xd800 && codepoint <= 0xdfff) ||
                      codepoint > 0x10ffff);
        }
        if (!valid) {
            append_escape(0xfffd);
            ++i;
        } else {
            append_escape(codepoint);
            i += count;
        }
    }
    out.push_back('"');
    return out;
}

std::string extract_cell(const std::string& cell) {
    return trim(strip_tags(cell));
}

std::string parse_table(const std::string& html) {
    // Normalize once; repeatedly lower-casing the full report for every cell
    // made large school reports unnecessarily expensive on low-memory phones.
    const std::string normalized = lower(html);
    std::vector<std::vector<std::string>> table;
    size_t pos = 0;
    while ((pos = normalized.find("<tr", pos)) != std::string::npos) {
        const size_t open_end = html.find('>', pos);
        if (open_end == std::string::npos) break;
        const size_t close = normalized.find("</tr", open_end + 1);
        if (close == std::string::npos) break;
        const std::string row_html = html.substr(open_end + 1, close - open_end - 1);
        const std::string normalized_row = normalized.substr(
            open_end + 1, close - open_end - 1);
        std::vector<std::string> row;
        size_t cell_pos = 0;
        while (cell_pos < row_html.size()) {
            const size_t td = normalized_row.find("<td", cell_pos);
            const size_t th = normalized_row.find("<th", cell_pos);
            size_t cell = std::string::npos;
            if (td == std::string::npos) cell = th;
            else if (th == std::string::npos) cell = td;
            else cell = td < th ? td : th;
            if (cell == std::string::npos) break;
            const bool is_header = normalized_row.compare(cell, 3, "<th") == 0;
            const size_t cell_open_end = row_html.find('>', cell);
            if (cell_open_end == std::string::npos) break;
            const std::string close_tag = is_header ? "</th" : "</td";
            const size_t cell_close = normalized_row.find(close_tag, cell_open_end + 1);
            if (cell_close == std::string::npos) break;
            row.push_back(extract_cell(row_html.substr(
                cell_open_end + 1, cell_close - cell_open_end - 1)));
            const size_t close_end = row_html.find('>', cell_close);
            if (close_end == std::string::npos) break;
            cell_pos = close_end + 1;
        }
        if (!row.empty()) table.push_back(std::move(row));
        const size_t row_end = html.find('>', close);
        if (row_end == std::string::npos) break;
        pos = row_end + 1;
    }

    // PSP exports often place a title, school details, or report metadata
    // before the actual column headings. Never assume the first <tr> is the
    // student header: locate the row containing the required stable NIC field.
    size_t header_index = std::string::npos;
    for (size_t r = 0; r < table.size(); ++r) {
        for (const auto& cell : table[r]) {
            if (normalized_header(cell) == "student nic id") {
                header_index = r;
                break;
            }
        }
        if (header_index != std::string::npos) break;
    }
    if (header_index == std::string::npos) return "[]";

    const std::vector<std::string>& headers = table[header_index];
    // JSON object keys must be unique and non-empty. A malformed report with
    // duplicate/blank headings could silently overwrite student fields when
    // Dart decodes it, so reject the table before producing any rows.
    std::vector<std::string> seen_headers;
    seen_headers.reserve(headers.size());
    for (const auto& header : headers) {
        const std::string normalized = normalized_header(header);
        if (normalized.empty() ||
            std::find(seen_headers.begin(), seen_headers.end(), normalized) !=
                seen_headers.end()) {
            return "[]";
        }
        seen_headers.push_back(normalized);
    }

    const auto nic = std::find_if(headers.begin(), headers.end(),
        [](const std::string& value) {
            return normalized_header(value) == "student nic id";
        });
    if (nic == headers.end()) return "[]";
    const size_t nic_column = static_cast<size_t>(nic - headers.begin());

    std::string json = "[";
    bool first_row = true;
    for (size_t r = header_index + 1; r < table.size(); ++r) {
        const auto& cells = table[r];
        if (cells.size() != headers.size() || nic_column >= cells.size()) continue;
        bool has_value = false;
        for (const auto& cell : cells) if (!trim(cell).empty()) has_value = true;
        if (!has_value || trim(cells[nic_column]).empty()) continue;

        // Repeated header rows can occur when a report is paginated.
        bool repeated_header = true;
        for (size_t column = 0; column < headers.size(); ++column) {
            if (normalized_header(cells[column]) != normalized_header(headers[column])) {
                repeated_header = false;
                break;
            }
        }
        if (repeated_header) continue;

        if (!first_row) json += ',';
        first_row = false;
        json += '{';
        for (size_t column = 0; column < headers.size(); ++column) {
            if (column) json += ',';
            json += json_quote(trim(headers[column]));
            json += ':';
            json += json_quote(trim(cells[column]));
        }
        json += '}';
    }
    json += ']';
    return json;
}

}  // namespace

#ifndef PSP_XLS_PARSER_HOST_TEST
// JNI is intentionally implemented in this single .cpp file; no custom .h
// is needed. Keep the package-independent Java native method name stable.
extern "C" JNIEXPORT jstring JNICALL
Java_org_techwithkaushik_student_1comparison_MainActivity_parsePspXlsToJson(
    JNIEnv* env, jobject /* thiz */, jbyteArray report) {
    if (report == nullptr) return env->NewStringUTF("[]");
    const jsize length = env->GetArrayLength(report);
    if (length <= 0) return env->NewStringUTF("[]");
    jbyte* bytes = env->GetByteArrayElements(report, nullptr);
    if (bytes == nullptr) return nullptr;
    std::string html(reinterpret_cast<const char*>(bytes),
                     static_cast<size_t>(length));
    env->ReleaseByteArrayElements(report, bytes, JNI_ABORT);
    const std::string json = parse_table(html);
    return env->NewStringUTF(json.c_str());
}

#endif  // PSP_XLS_PARSER_HOST_TEST
