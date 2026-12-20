package com.sudanmarket.shared.settings;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.time.Instant;

@Entity
@Table(name = "platform_settings")
@Getter
@Setter
@NoArgsConstructor
public class PlatformSetting {

    @Id
    @Column(length = 128)
    private String settingKey;

    @Column(nullable = false, length = 512)
    private String settingValue;

    @Column(nullable = false)
    private Instant updatedAt = Instant.now();
}
