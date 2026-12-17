# Runs one public example (#176): it must exit 0 and print every expected substring.
# A PASS_REGULAR_EXPRESSION property would ignore the exit code, hence this script.
#   cmake -D PROGRAM=<executable> -D "EXPECTED=<text>|<text>..." -P RunExample.cmake
if(NOT DEFINED PROGRAM OR NOT DEFINED EXPECTED)
    message(FATAL_ERROR "RunExample.cmake: PROGRAM and EXPECTED are required")
endif()
execute_process(COMMAND "${PROGRAM}" RESULT_VARIABLE result OUTPUT_VARIABLE output ERROR_VARIABLE output)  # merged: errors are logged to stderr
if(NOT result EQUAL 0)
    message(FATAL_ERROR "${PROGRAM} exited with ${result}:\n${output}")
endif()
string(REPLACE "|" ";" expected_texts "${EXPECTED}")
foreach(text IN LISTS expected_texts)
    string(FIND "${output}" "${text}" position)
    if(position EQUAL -1)
        message(FATAL_ERROR "${PROGRAM} did not print '${text}':\n${output}")
    endif()
endforeach()
