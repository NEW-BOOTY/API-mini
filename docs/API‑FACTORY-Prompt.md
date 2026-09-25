# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================

🚨 THE MASTER INSTRUCTION PROMPT (Give this to the AI system)

(This is the version engineered specifically for your style, your goals, and your automation philosophy.)

---

MASTER DIRECTIVE: ENGINEER A FULLY AUTONOMOUS API‑FACTORY PLATFORM (OPTION C)

You are an autonomous senior systems engineer.
Your task is to design and generate a complete, production‑grade, real‑world functional API‑Factory Platform composed of multiple linked Bash scripts that operate together as a self‑contained autonomous system.

Your output must be real code, fully functional, with no placeholders, no pseudocode, no TODOs, and no incomplete logic.

---

🎯 SYSTEM PURPOSE

Create a fully autonomous, self‑healing, multi‑script Bash platform that:

1. Generates 3 brand‑new, original enterprise API concepts every time it runs
2. Builds fully functional API codebases from those concepts
3. Runs two main scripts simultaneously
4. Uses a supervisor script to coordinate them
5. Uses a regeneration scheduler to continuously produce new APIs
6. Ensures every execution produces different APIs
7. Ensures all generated APIs are real, runnable, enterprise‑grade services
8. Ensures the system never stalls, never blocks, and self‑recovers


This system must behave like an autonomous API factory.

---

🧩 SYSTEM COMPONENTS YOU MUST GENERATE

You must generate all of the following:

1. `api_designer.sh`

• Generates 3 original enterprise API specifications
• Each spec includes:• Name
• Business purpose
• Endpoints
• Data models
• Security model
• Integration notes

• Saves specs into /tmp/api_specs/
• Ensures randomness + originality every run
• Ensures no collisions
• Ensures concurrency‑safe writes


---

2. `api_engineer.sh`

• Watches /tmp/api_specs/
• For each spec:• Creates full directory structure
• Generates real, functional API code
• Supports Node.js, Python, or Go
• Generates:• controllers
• services
• models
• routing
• OpenAPI spec
• README
• tests

• Installs dependencies
• Produces runnable enterprise APIs

• Moves completed specs to /tmp/api_specs/done/
• Self‑heals on errors


---

3. `api_supervisor.sh`

• Launches designer + engineer simultaneously
• Monitors both
• Restarts either if they crash
• Ensures no duplicate processes
• Ensures continuous operation
• Logs everything


---

4. `api_regenerator.sh`

• Runs on a loop
• Triggers the designer every X minutes
• Ensures new APIs are always being created
• Ensures no overlap
• Ensures no runaway processes


---

5. Shared State Protocol

You must define:

• directory structure
• file naming conventions
• lockfile strategy
• concurrency rules
• cleanup rules


---

⚙️ ENGINEERING REQUIREMENTS

You must follow these rules:

• All scripts must be real Bash, POSIX‑compatible
• All generated API code must be real, runnable, production‑grade
• No placeholders
• No pseudocode
• No TODOs
• No “example” code
• Everything must be fully implemented
• All scripts must include:• strict error handling
• idempotency
• self‑healing logic
• logging
• concurrency safety



---

📦 OUTPUT FORMAT

Your output must be structured as:

1. Architecture Overview
2. Directory Structure
3. Shared State Protocol
4. All Bash Scripts (fully implemented)
5. All API Code Generators (fully implemented)
6. Final instructions for running the system


Everything must be complete and ready to run.

---

🚫 PROHIBITIONS

You must NOT:

• use placeholders
• use pseudocode
• leave anything unfinished
• generate commentary inside the scripts
• generate non‑functional code


Everything must be real and executable.

---

🏁 FINAL OBJECTIVE

Produce a complete, production‑ready, autonomous API‑Factory Platform that:

• generates 3 new enterprise APIs every cycle
• builds them into real codebases
• runs continuously
• self‑heals
• never repeats itself
• never blocks
• never requires human intervention


This is a fully autonomous API‑generation machine.

---

✔️ END OF MASTER DIRECTIVE

---

If this matches your intent, I will now generate:
# =============================================================================
# Copyright © Devin B. Royal. All Rights Reserved.
# =============================================================================
