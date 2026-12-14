cmake_minimum_required(VERSION 3.22.1)
project(student_comparison_psp LANGUAGES CXX)

add_library(
    psp_xls_parser
    SHARED
    psp_xls_to_json.cpp
)

target_compile_features(psp_xls_parser PRIVATE cxx_std_17)
target_compile_options(psp_xls_parser PRIVATE -Wall -Wextra -Werror=return-type)
