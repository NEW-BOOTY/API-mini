/** Copyright © 2024 Devin B. Royal. All Rights Reserved. */

from qiskit import QuantumCircuit, Aer, transpile, execute
from qiskit.visualization import plot_histogram
import sys
import json

def create_quantum_state(qubits):
    qc = QuantumCircuit(qubits)
    qc.h(range(qubits))
    return qc

def apply_hadamard(qc, qubit):
    qc.h(qubit)

def apply_pauli_x(qc, qubit):
    qc.x(qubit)

def measure(qc):
    qc.measure_all()
    backend = Aer.get_backend('qasm_simulator')
    compiled_circuit = transpile(qc, backend)
    job = execute(compiled_circuit, backend, shots=1024)
    result = job.result()
    counts = result.get_counts(qc)
    return counts

def main():
    operation = sys.argv[1]
    qubits = int(sys.argv[2])
    qubit = int(sys.argv[3]) if len(sys.argv) > 3 else None

    if operation == "create":
        qc = create_quantum_state(qubits)
    elif operation == "hadamard":
        qc = create_quantum_state(qubits)
        apply_hadamard(qc, qubit)
    elif operation == "pauli_x":
        qc = create_quantum_state(qubits)
        apply_pauli_x(qc, qubit)
    elif operation == "measure":
        qc = create_quantum_state(qubits)
        counts = measure(qc)
        print(json.dumps(counts))
        return

    qc.measure_all()
    backend = Aer.get_backend('qasm_simulator')
    compiled_circuit = transpile(qc, backend)
    job = execute(compiled_circuit, backend, shots=1024)
    result = job.result()
    counts = result.get_counts(qc)
    print(json.dumps(counts))

if __name__ == "__main__":
    main()
