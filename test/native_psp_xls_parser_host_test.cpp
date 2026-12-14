#define PSP_XLS_PARSER_HOST_TEST
#include "../android/app/src/main/cpp/psp_xls_to_json.cpp"

#include <cassert>
#include <iostream>

int main() {
    const std::string report =
        "<table>"
        "<tr><th>Student<br>NIC ID</th><th>Student Name</th></tr>"
        "<tr><td>NIC-001</td><td>Ravi&#2361; Kumar</td></tr>"
        "<tr><td>NIC-002</td><td>&#x939;&#x93f;ma</td></tr>"
        "<tr><td>NIC-003</td><td>A<br>B</td></tr>"
        "<tr><td>NIC-004</td><td>&#xD800;</td></tr>"
        "</table>";

    const std::string json = parse_table(report);
    assert(json.find("\"Student<br>NIC ID\"") == std::string::npos);
    assert(json.find("\"Student NIC ID\":\"NIC-001\"") != std::string::npos);
    assert(json.find("\"Student Name\":\"Ravi\\u0939 Kumar\"") != std::string::npos);
    assert(json.find("\"Student Name\":\"\\u0939\\u093fma\"") != std::string::npos);
    assert(json.find("\"Student Name\":\"A B\"") != std::string::npos);
    assert(json.find("&#xD800;") != std::string::npos);

    std::cout << "PSP native parser host tests passed\n";
    return 0;
}
