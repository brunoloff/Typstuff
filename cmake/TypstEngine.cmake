# Builds the Typst engine (engine/, a Rust crate) as a static library with Cargo, as part of the
# build, and offers it as the target typstuff_typst_engine. Cargo decides itself what to rebuild.
set(typstuff_engine_dir "${CMAKE_CURRENT_SOURCE_DIR}/engine")
# One Cargo target folder for every build folder: the engine is large to build.
set(typstuff_engine_target_dir "${typstuff_engine_dir}/target")
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(typstuff_engine_profile debug)
    set(typstuff_engine_profile_flag)
else()
    set(typstuff_engine_profile release)
    set(typstuff_engine_profile_flag --release)
endif()
set(typstuff_engine_library
    "${typstuff_engine_target_dir}/${typstuff_engine_profile}/${CMAKE_STATIC_LIBRARY_PREFIX}typstuff_typst${CMAKE_STATIC_LIBRARY_SUFFIX}")

# With LaTeX's engine (TYPSTUFF_LATEX): the crate's latex feature, which links PhiTeX.
set(typstuff_engine_features)
if(TYPSTUFF_LATEX)
    set(typstuff_engine_features --features latex)
endif()

find_program(TYPSTUFF_CARGO cargo REQUIRED)
add_custom_target(typstuff_typst_cargo
    COMMAND ${CMAKE_COMMAND} -E env RUSTUP_TOOLCHAIN=1.96.1 CARGO_TARGET_DIR=${typstuff_engine_target_dir}
        ${TYPSTUFF_CARGO} build --locked --manifest-path ${typstuff_engine_dir}/Cargo.toml
        --lib ${typstuff_engine_profile_flag} ${typstuff_engine_features}
    BYPRODUCTS "${typstuff_engine_library}"
    WORKING_DIRECTORY "${typstuff_engine_dir}"
    USES_TERMINAL
    COMMENT "Building the Typst engine with Cargo")

add_library(typstuff_typst_engine STATIC IMPORTED GLOBAL)
set_target_properties(typstuff_typst_engine PROPERTIES
    IMPORTED_LOCATION "${typstuff_engine_library}"
    INTERFACE_INCLUDE_DIRECTORIES "${typstuff_engine_dir}/include")
# What Rust's standard library and the engine's dependencies need from the system, as
# `cargo rustc --crate-type staticlib -- --print native-static-libs` lists it: OpenSSL for
# package downloads (native-tls), and on Linux -lgcc_s -lutil -lrt -lpthread -lm -ldl -lc.
find_package(Threads REQUIRED)
find_package(OpenSSL REQUIRED)
set_property(TARGET typstuff_typst_engine APPEND PROPERTY INTERFACE_LINK_LIBRARIES
    OpenSSL::SSL OpenSSL::Crypto Threads::Threads ${CMAKE_DL_LIBS})
if(CMAKE_SYSTEM_NAME STREQUAL "Linux")
    # Unwinding (panics are caught at the C interface), and glibc's split-out libraries.
    set_property(TARGET typstuff_typst_engine APPEND PROPERTY INTERFACE_LINK_LIBRARIES
        gcc_s util rt m)
endif()
add_dependencies(typstuff_typst_engine typstuff_typst_cargo)
