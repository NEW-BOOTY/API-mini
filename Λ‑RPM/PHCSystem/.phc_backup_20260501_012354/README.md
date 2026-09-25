# =========================  PHC-INTERPRETER MODULE  ===========================

# ---------- phc-interpreter/BUILD ----------
cat > phc-interpreter/BUILD << 'EOF'
package(default_visibility = ["//visibility:public"])

java_library(name = "util", srcs = glob(["src/main/java/com/devinroyal/phc/util/*.java"]))
java_library(name = "core", srcs = glob(["src/main/java/com/devinroyal/phc/core/*.java"]), deps = [":util"])
java_library(name = "logic", srcs = glob(["src/main/java/com/devinroyal/phc/logic/*.java"]), deps = [":util"])
java_library(name = "engine", srcs = glob(["src/main/java/com/devinroyal/phc/engine/*.java"]), deps = [":core", ":logic", ":util"])
java_library(name = "lambda", srcs = glob(["src/main/java/com/devinroyal/phc/lambda/*.java"]), deps = [":core", ":util"])

java_binary(name = "Main",       main_class = "com.devinroyal.phc.Main",       runtime_deps = [":engine", ":lambda"])
java_binary(name = "LambdaMain", main_class = "com.devinroyal.phc.lambda.LambdaMain", runtime_deps = [":lambda"])
