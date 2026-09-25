/* * Copyright © 2026 Devin B. Royal. * All Rights Reserved. | Status: Active Engineering. */
package com.royal.crypto;
import java.nio.ByteBuffer;

public class Aura7Engine {
    private long[] state = new long[8];
    public Aura7Engine(byte[] key, byte[] nonce) {
        ByteBuffer k = ByteBuffer.wrap(key);
        for(int i=0; i<4; i++) state[i] = k.getLong() ^ 0x5A827999L;
        for(int i=4; i<8; i++) state[i] = ByteBuffer.wrap(nonce).getLong() ^ 0xCA62C1D6L;
    }
    public void fold() {
        for(int i=0; i<8; i++) state[i] = Long.rotateLeft(state[i], 17) ^ (state[(i+1)%8] + 0x6ED9EBA1L);
    }
    public byte[] process(byte[] data) {
        byte[] out = new byte[data.length];
        for(int i=0; i<data.length; i++) { fold(); out[i] = (byte)(data[i] ^ (state[i%8] & 0xFF)); }
        return out;
    }
}
