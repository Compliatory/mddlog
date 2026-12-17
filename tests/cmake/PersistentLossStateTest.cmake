# Runs the loss-state example as successive starts of one host.
foreach(required_var PROGRAM WORK_DIR)
    if(NOT DEFINED ${required_var})
        message(FATAL_ERROR "PersistentLossStateTest.cmake: ${required_var} must be set with -D")
    endif()
endforeach()
file(REMOVE_RECURSE "${WORK_DIR}")
file(MAKE_DIRECTORY "${WORK_DIR}")

function(start expected)
    execute_process(COMMAND "${PROGRAM}" "${WORK_DIR}/state" ${ARGN} RESULT_VARIABLE result OUTPUT_QUIET)
    if(NOT result EQUAL expected)
        message(FATAL_ERROR "start '${ARGN}': exit ${result}, expected ${expected}")
    endif()
endfunction()

start(0)
start(0)                              # a clean stop needs no acknowledgement
start(0 --interrupt)
start(3)                              # an interrupted session does
start(0 --acknowledge)
start(4 --overflow)                   # a refused admission is remembered
start(3)
start(0 --acknowledge)

file(REMOVE "${WORK_DIR}/state")
file(MAKE_DIRECTORY "${WORK_DIR}/state")   # present but not readable as a state
start(3)
file(REMOVE_RECURSE "${WORK_DIR}/state")
file(WRITE "${WORK_DIR}/state" "clean\nand more\n")   # not exactly what a clean stop writes
start(3)
