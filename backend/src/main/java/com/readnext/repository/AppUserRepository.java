package com.readnext.repository;

import com.readnext.entity.AppUser;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface AppUserRepository extends JpaRepository<AppUser, String> {
    Optional<AppUser> findByUsernameIgnoreCaseAndDeletedAtIsNull(String username);
    Optional<AppUser> findByIdAndDeletedAtIsNull(String id);
    boolean existsByUsernameIgnoreCase(String username);
    List<AppUser> findAllByDeletedAtIsNullOrderByCreatedAtDesc();
}
