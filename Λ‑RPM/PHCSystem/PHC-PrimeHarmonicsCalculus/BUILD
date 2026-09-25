package(default_visibility = ["//visibility:public"])
java_library(name = "visual", srcs = glob(["src/main/java/com/devinroyal/phc/visual/*.java"]), deps = ["//phc-interpreter:core", "//phc-interpreter:util"])
java_library(name = "logic",  srcs = glob(["src/main/java/com/devinroyal/phc/logic/*.java"]),  deps = ["//phc-interpreter:util"])
java_binary(name = "PHCLauncher", main_class = "PHCLauncher", runtime_deps = [":visual", ":logic"])
