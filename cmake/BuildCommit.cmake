# Writes the commit the source is at (with "-dirty" when tracked files changed) to OUTPUT, for
# bug reports: run at every build, it touches OUTPUT only when the commit changes. "unknown"
# outside a git checkout (a source archive).
#   cmake -DSOURCE=<source dir> -DOUTPUT=<header> -P BuildCommit.cmake
set(commit "unknown")
find_program(git_program git)
if(git_program)
    execute_process(COMMAND "${git_program}" -C "${SOURCE}" rev-parse HEAD
        OUTPUT_VARIABLE head OUTPUT_STRIP_TRAILING_WHITESPACE RESULT_VARIABLE head_failed
        ERROR_QUIET)
    if(NOT head_failed)
        set(commit "${head}")
        execute_process(COMMAND "${git_program}" -C "${SOURCE}" status --porcelain
            --untracked-files=no OUTPUT_VARIABLE changes ERROR_QUIET)
        if(NOT changes STREQUAL "")
            string(APPEND commit "-dirty")
        endif()
    endif()
endif()
set(content "#pragma once\n#define PEERTYPE_BUILD_COMMIT \"${commit}\"\n")
set(old "")
if(EXISTS "${OUTPUT}")
    file(READ "${OUTPUT}" old)
endif()
if(NOT old STREQUAL content)
    file(WRITE "${OUTPUT}" "${content}")
endif()
