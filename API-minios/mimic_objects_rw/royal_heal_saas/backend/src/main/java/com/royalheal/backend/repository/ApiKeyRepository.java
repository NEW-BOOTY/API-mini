package com.royalheal.backend.repository;
import com.royalheal.backend.model.ApiKeyEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;
public interface ApiKeyRepository extends JpaRepository<ApiKeyEntity, String> {
    Optional<ApiKeyEntity> findByHashedKey(String hashedKey);
}
