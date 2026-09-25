/*
 * © 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved. Proprietary and Confidential. No license granted. Unauthorized use prohibited.
 */

package com.devinroyal.resonance.models;

import java.util.Objects;

/**
 * Immutable FlagshipProject with validation and defensive copying.
 */
public final class FlagshipProject {
    private final String copyright = "© 2025 Devin B. Royal, Denton County, Texas — All Rights Reserved. Proprietary and Confidential. No license granted. Unauthorized use prohibited.";
    private final String id;

    public FlagshipProject(String id) {
        if (id == null || id.trim().isEmpty()) {
            throw new IllegalArgumentException("ID must be non-null and non-empty");
        }
        this.id = Objects.requireNonNull(id.trim());
    }

    public String getId() {
        return id;
    }

    @Override
    public boolean equals(Object o) {
        if (this == o) return true;
        if (o == null || getClass() != o.getClass()) return false;
        FlagshipProject other = (FlagshipProject) o;
        return id.equals(other.id);
    }

    @Override
    public int hashCode() {
        return Objects.hash(id);
    }
}
