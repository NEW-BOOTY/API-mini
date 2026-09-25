Below is a comprehensive command reference for your Chimera polyglot project, grouped by purpose. Unless explicitly marked UNSAFE, all commands are harmless because you have already replaced the original break_tool with a dummy script.

🏗️ Foundation Commands

./build_all.sh

What it does: Compiles the C binary (bin/break_tool), builds the Java JAR (bin/java-mimics.jar), and installs Node.js dependencies (src/js/node_modules).
Run after: Cloning or modifying source files.
Requirements:

gcc (build-essential)
javac / jar (JDK)
npm (Node.js)
bash
./build_all.sh
🚀 Running Scenarios (Orchestrator)

./run.sh <scenario-file>

What it does: Launches the Python orchestrator (src/py/chimera.py) with the given YAML scenario. The orchestrator spawns polyglot agents and runs break/rebuild phases as defined.
Safe if: The bin/break_tool remains a dummy script.
Examples:

bash
# Safe demonstration (reads only, no damage)
./run.sh scenarios/safe_demo.yaml

# Original destructive scenario — NOW SAFE because of dummy break_tool
./run.sh scenarios/full_assault.yaml
Output: Logs appear in the terminal and (if configured) in logs/.

python3 src/py/chimera.py <scenario-file>

Same as ./run.sh, just calling the orchestrator directly. Useful if you need to pass extra Python flags.

bash
python3 src/py/chimera.py scenarios/safe_demo.yaml
🕵️ Running Individual Agents Standalone

Python Agent

bash
python3 src/py/mimics/generic_mimic.py <type> <target> [actions...]
Types & examples:

Type	Example (safe)	What it does
web	python3 src/py/mimics/generic_mimic.py web "http://example.com" fetch	Fetches page and prints first 200 chars.
device	python3 src/py/mimics/generic_mimic.py device "192.0.2.1:80" test	Attempts TCP connect, reports port open/closed.
command	python3 src/py/mimics/generic_mimic.py command "whoami" exec	Executes the command on your system! Use with caution.
Safe actions: fetch (web), test (device) – these only read.
Potentially unsafe: post, send, exec – these write or execute. Even the dummy script will simulate them, but with the real break_tool they could do harm.

JavaScript Agent (Node.js)

bash
node src/js/mimics/generic_mimic.js <target> [actions...]
Examples:

bash
# Web fetch (target must start with http)
node src/js/mimics/generic_mimic.js "http://example.com" fetch

# Port test (target as IP:port)
node src/js/mimics/generic_mimic.js "192.0.2.1:80" test
What they do:

fetch → axios GET, prints first 200 chars.
test → creates a TCP socket, prints “Port open” or “Port closed”.
No file writes.
Java Agent

The Java mimics are bundled into a JAR. The launcher is:

bash
java -cp bin/java-mimics.jar MimicLauncher <type> <target> [actions...]
Examples:

bash
# Web mimic (does a GET)
java -cp bin/java-mimics.jar MimicLauncher web "http://example.com" fetch

# Another web action
java -cp bin/java-mimics.jar MimicLauncher web "http://example.com" post
Currently implemented: only the web type. The list_classes action is not recognized; the launcher will likely do nothing or error harmlessly. Writes (e.g., post) send a real HTTP POST request – harmless to your system but could trigger a remote server.

C Binary (break_tool)

Your current dummy script:

bash
./bin/break_tool break 3                  # prints safe message
./bin/break_tool mimic "/tmp/test" corrupt  # prints safe message
Real C binary (if you had it):

bash
./bin/break_tool break 3   # UNSAFE – degrades kernel, corrupts configs, wipes logs
./bin/break_tool mimic "/etc/passwd" corrupt  # UNSAFE – appends junk to file
🐳 Running in Docker (Ultimate Sandbox)

Safe Docker build (uses dummy break_tool)

bash
docker build -t chimera-safe -f- . <<'DOCKERFILE'
FROM ubuntu:22.04
RUN apt update && apt install -y python3-pip openjdk-11-jdk nodejs npm netcat-openbsd build-essential
WORKDIR /chimera
COPY . .
RUN ./build_all.sh
# keep the existing dummy break_tool
CMD ["./run.sh", "scenarios/safe_demo.yaml"]
DOCKERFILE

docker run --rm -it chimera-safe
Real destructive Docker build (recreates the dangerous binary)

bash
docker build -t chimera-destructive -f- . <<'DOCKERFILE'
FROM ubuntu:22.04
RUN apt update && apt install -y python3-pip openjdk-11-jdk nodejs npm netcat-openbsd build-essential
WORKDIR /chimera
COPY . .
RUN ./build_all.sh            # recompiles, creating the REAL break_tool
RUN pip install pyyaml requests
CMD ["./run.sh", "scenarios/full_assault.yaml"]
DOCKERFILE

# UNSAFE – run only in a container/vm you intend to destroy
docker run --rm -it --name chimera-destroyer chimera-destructive
✨ Creating and Modifying Scenarios

Scenarios are YAML files in scenarios/. You can copy the safe demo and extend it.

Minimal safe scenario (only reads)

yaml
name: "my safe test"
phases:
  - agent:
      language: python
      target: "http://example.com"
      actions: ["fetch"]
Adding a break phase (now safe with dummy)

yaml
  - break:
      level: 2
      modules: ["kernel_degrade", "wipe_logs"]
Currently the dummy script just prints the intent. If you restore the real break_tool, this would cause actual damage.

Valid agent languages:

python
javascript
java
c
Valid agent types (implicit):

python: web, device, command
javascript: web (starts with http), device
java: currently only “web”
c: uses the break_tool binary; type is inferred from first argument.
🔧 Maintenance & Utility Commands

Check project structure

bash
tree -L 2
Rebuild only C component

bash
make -C src/c
Rebuild only Java component

bash
cd src/java && ./build.sh
Clean build artifacts (manual)

bash
rm -f bin/break_tool bin/java-mimics.jar bin/java-classes/**/*.class
# or just re-run build_all.sh
View logs (if any)

bash
ls -l logs/
☢️ Restoring the Real Dangerous Binary (For Responsible Testing)

If you ever want to test with the real destructive C code in a safe VM, you can either:

Recompile from source (after removing the dummy script):

bash
rm -f bin/break_tool
make -C src/c
This produces the real break_tool.
Rename the backup (if you kept it as bin/break_tool.real):

bash
mv bin/break_tool.real bin/break_tool
After that, running ./bin/break_tool break 3 will damage the system. Only do this in an isolated environment.

📋 Summary of All Safe Commands (What You Can Run Right Now)

Command	Effect
./build_all.sh	Builds everything
./run.sh scenarios/safe_demo.yaml	Safe demo: web fetch, port test, dummy break message
python3 src/py/mimics/generic_mimic.py web http://example.com fetch	Fetches example.com
node src/js/mimics/generic_mimic.js 192.0.2.1:80 test	Port test (will show closed)
java -cp bin/java-mimics.jar MimicLauncher web http://example.com fetch	Java GET request
./bin/break_tool break 3	Prints “Would run level 3…” – harmless
./bin/break_tool mimic /tmp/test corrupt	Prints harmless message
docker run --rm -it chimera-safe	Runs the safe demo inside Docker
Everything above will not modify your real system. You can experiment freely.

Enjoy exploring your polyglot framework, and always keep one finger on the snapshot button if you ever dare to wake the real beast inside! 🐉🔥