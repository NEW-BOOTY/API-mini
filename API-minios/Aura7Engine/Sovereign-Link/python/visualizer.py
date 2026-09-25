# * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering.
import matplotlib.pyplot as plt
import numpy as np
import sys

def visualize_aura7_entropy(data_bytes):
    """
    Analyzes the bit-distribution and spatial entropy of the Aura-7 keystream.
    """
    # Convert bytes to a bit array for distribution analysis
    bits = np.unpackbits(np.frombuffer(data_bytes, dtype=np.uint8))
    
    # 1. Spatial Entropy Map (8x8 grid for internal state visualization)
    grid_size = int(np.sqrt(len(bits)))
    if grid_size**2 > len(bits): grid_size -= 1
    display_grid = bits[:grid_size**2].reshape((grid_size, grid_size))

    plt.figure(figsize=(10, 5))
    
    # Subplot 1: Bit Density Heatmap
    plt.subplot(1, 2, 1)
    plt.imshow(display_grid, cmap='inferno', interpolation='nearest')
    plt.title("Aura-7 Spatial Entropy Map")
    plt.colorbar(label="Bit State (0/1)")

    # Subplot 2: Bit Frequency Histogram
    plt.subplot(1, 2, 2)
    plt.hist(bits, bins=2, color='cyan', edgecolor='black', alpha=0.7)
    plt.xticks([0, 1])
    plt.title("Bit Frequency Distribution")
    plt.xlabel("Bit Value")
    plt.ylabel("Count")

    plt.tight_layout()
    plt.savefig("../shared_assets/entropy_audit_latest.png")
    print("[+] Entropy Visualization Exported to /shared_assets/")
    plt.show()

if __name__ == "__main__":
    # Simulate receiving 1KB of Aura-7 keystream
    sample_stream = np.random.bytes(1024) 
    visualize_aura7_entropy(sample_stream)