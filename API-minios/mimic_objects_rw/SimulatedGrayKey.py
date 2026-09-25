import os
import json
import hashlib
from datetime import datetime
import tkinter as tk
from tkinter import filedialog, messagebox, scrolledtext

class SimulatedGrayKey:
    def __init__(self, device_id, os_type="iOS", version="17.0"):
        self.device_id = device_id
        self.os_type = os_type
        self.version = version
        self.extracted_data = {}
        self.log = []
        self.integration_config = {}

    def connect_device(self):
        self.log_event("Device connected")
        return f"Connected to {self.os_type} device {self.device_id} running {self.version}"

    def extract_file_system(self, mock_files):
        self.log_event("Starting file system extraction")
        for file_path, content in mock_files.items():
            hash_val = hashlib.sha256(content.encode()).hexdigest()
            self.extracted_data[file_path] = {
                "content": content,
                "sha256": hash_val,
                "timestamp": datetime.utcnow().isoformat()
            }
        self.log_event("Extraction complete")
        return self.extracted_data

    def generate_report(self, output_path="graykey_report.json"):
        self.log_event("Generating forensic report")
        report = {
            "device_id": self.device_id,
            "os_type": self.os_type,
            "version": self.version,
            "extracted_data": self.extracted_data,
            "log": self.log,
            "integration": self.integration_config
        }
        with open(output_path, "w") as f:
            json.dump(report, f, indent=2)
        return output_path

    def log_event(self, message):
        timestamp = datetime.utcnow().isoformat()
        self.log.append(f"{timestamp} - {message}")

    def load_integration_config(self, path="Magnet_Integration.json"):
        if os.path.exists(path):
            with open(path, "r") as f:
                self.integration_config = json.load(f)
            self.log_event("Loaded Magnet_Integration.json")
        else:
            self.log_event("Magnet_Integration.json not found")

# GUI Implementation
class GrayKeyGUI:
    def __init__(self, root):
        self.root = root
        self.root.title("Simulated GrayKey Forensic Tool")
        self.device = SimulatedGrayKey(device_id="ABC123XYZ")
        self.device.load_integration_config()

        self.setup_gui()

    def setup_gui(self):
        tk.Label(self.root, text="Simulated GrayKey Forensic Tool", font=("Arial", 16)).pack(pady=10)

        self.log_area = scrolledtext.ScrolledText(self.root, width=80, height=20)
        self.log_area.pack(pady=10)

        btn_frame = tk.Frame(self.root)
        btn_frame.pack()

        tk.Button(btn_frame, text="Connect Device", command=self.connect_device).grid(row=0, column=0, padx=5)
        tk.Button(btn_frame, text="Extract Files", command=self.extract_files).grid(row=0, column=1, padx=5)
        tk.Button(btn_frame, text="Generate Report", command=self.generate_report).grid(row=0, column=2, padx=5)

    def connect_device(self):
        msg = self.device.connect_device()
        self.log_area.insert(tk.END, msg + "\n")

    def extract_files(self):
        mock_files = {
            "/private/notes.txt": "This is a confidential note.",
            "/photos/image1.jpg": "binarydata123",
            "/messages/chat.log": "Chat with contact X"
        }
        self.device.extract_file_system(mock_files)
        self.log_area.insert(tk.END, "Files extracted:\n" + "\n".join(mock_files.keys()) + "\n")

    def generate_report(self):
        path = self.device.generate_report()
        self.log_area.insert(tk.END, f"Report generated: {path}\n")
        messagebox.showinfo("Report Generated", f"Report saved to {path}")

# Run the GUI
if __name__ == "__main__":
    root = tk.Tk()
    app = GrayKeyGUI(root)
    root.mainloop()
