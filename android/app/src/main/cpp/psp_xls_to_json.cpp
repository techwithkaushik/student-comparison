#include <jni.h>

#include <cctype>
#include <string>
#include <vector>

namespace {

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
                if (used != entity.size() - offset || code > 0x7f) {
                    out.append(input, i, end - i + 1);
                } else {
                    out.push_back(static_cast<char>(code));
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
    for (char ch : input) {
        if (ch == '<') {
            in_tag = true;
            continue;
        }
        if (ch == '>') {
            in_tag = false;
            continue;
        }
        if (!in_tag) out.push_back(ch);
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

std::string json_quote(const std::string& value) {
    static const char hex[] = "0123456789abcdef";
    std::string out = "\"";
    for (unsigned char ch : value) {
        switch (ch) {
            case '"': out += "\\\""; break;
            case '\\': out += "\\\\"; break;
            case '\b': out += "\\b"; break;
            case '\f': out += "\\f"; break;
            case '\n': out += "\\n"; break;
            case '\r': out += "\\r"; break;
            case '\t': out += "\\t"; break;
            default:
                if (ch < 0x20) {
                    out += "\\u00";
                    out.push_back(hex[ch >> 4]);
                    out.push_back(hex[ch & 15]);
                } else out.push_back(static_cast<char>(ch));
        }
    }
    out.push_back('"');
    return out;
}

std::string extract_cell(const std::string& cell) {
    return trim(strip_tags(cell));
}

std::string parse_table(const std::string& html) {
    std::vector<std::vector<std::string>> table;
    size_t pos = 0;
    while ((pos = lower(html).find("<tr", pos)) != std::string::npos) {
        const size_t open_end = html.find('>', pos);
        if (open_end == std::string::npos) break;
        const size_t close = lower(html).find("</tr", open_end + 1);
        if (close == std::string::npos) break;
        const std::string row_html = html.substr(open_end + 1, close - open_end - 1);
        std::vector<std::string> row;
        size_t cell_pos = 0;
        while (cell_pos < row_html.size()) {
            const size_t td = lower(row_html).find("<td", cell_pos);
            const size_t th = lower(row_html).find("<th", cell_pos);
            size_t cell = std::string::npos;
            if (td == std::string::npos) cell = th;
            else if (th == std::string::npos) cell = td;
            else cell = td < th ? td : th;
            if (cell == std::string::npos) break;
            const bool is_header = lower(row_html).compare(cell, 3, "<th") == 0;
            const size_t cell_open_end = row_html.find('>', cell);
            if (cell_open_end == std::string::npos) break;
            const std::string close_tag = is_header ? "</th" : "</td";
            const size_t cell_close = lower(row_html).find(close_tag, cell_open_end + 1);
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

    if (table.size() < 2) return "[]";
    const std::vector<std::string>& headers = table.front();
    std::string json = "[";
    bool first_row = true;
    for (size_t r = 1; r < table.size(); ++r) {
        const auto& cells = table[r];
        bool has_value = false;
        for (const auto& cell : cells) if (!cell.empty()) has_value = true;
        if (!has_value) continue;
        if (!first_row) json += ',';
        first_row = false;
        json += '{';
        const size_t count = headers.size() < cells.size() ? headers.size() : cells.size();
        for (size_t c = 0; c < count; ++c) {
            if (c) json += ',';
            json += json_quote(trim(headers[c]));
            json += ':';
            json += json_quote(cells[c]);
        }
        json += '}';
    }
    json += ']';
    return json;
}

}  // namespace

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
