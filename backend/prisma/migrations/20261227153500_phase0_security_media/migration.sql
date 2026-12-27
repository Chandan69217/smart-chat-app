-- Additive Phase 0 migration: OTP hashing/lockout, chat lock PIN hash,
-- per-user chat clear/hide & delete-for-me, disappearing message expiry,
-- MediaAsset metadata, and authoritative CallSession tracking.

-- AlterTable: User
ALTER TABLE `User`
    ADD COLUMN `otpHash` VARCHAR(191) NULL,
    ADD COLUMN `otpAttempts` INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN `otpLockedUntil` DATETIME(3) NULL,
    ADD COLUMN `chatLockPinHash` VARCHAR(191) NULL,
    MODIFY COLUMN `chatLockPin` VARCHAR(191) NULL;

-- AlterTable: ChatParticipant
ALTER TABLE `ChatParticipant`
    ADD COLUMN `clearedAt` DATETIME(3) NULL,
    ADD COLUMN `hiddenAt` DATETIME(3) NULL;

-- AlterTable: ChatMessage
ALTER TABLE `ChatMessage`
    ADD COLUMN `expiresAt` DATETIME(3) NULL,
    ADD INDEX `ChatMessage_expiresAt_idx`(`expiresAt`);

-- CreateTable: DeletedMessage
CREATE TABLE `DeletedMessage` (
    `id` VARCHAR(191) NOT NULL,
    `userId` VARCHAR(191) NOT NULL,
    `messageId` VARCHAR(191) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    INDEX `DeletedMessage_userId_idx`(`userId`),
    UNIQUE INDEX `DeletedMessage_userId_messageId_key`(`userId`, `messageId`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable: MediaAsset
CREATE TABLE `MediaAsset` (
    `id` VARCHAR(191) NOT NULL,
    `ownerId` VARCHAR(191) NOT NULL,
    `purpose` ENUM('CHAT_MEDIA', 'VOICE', 'DOCUMENT', 'AVATAR', 'GROUP_ICON', 'STATUS') NOT NULL DEFAULT 'CHAT_MEDIA',
    `storageKey` VARCHAR(191) NOT NULL,
    `thumbnailKey` VARCHAR(191) NULL,
    `mimeType` VARCHAR(191) NOT NULL,
    `sizeBytes` INTEGER NOT NULL,
    `originalName` VARCHAR(191) NOT NULL,
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),

    UNIQUE INDEX `MediaAsset_storageKey_key`(`storageKey`),
    INDEX `MediaAsset_ownerId_purpose_idx`(`ownerId`, `purpose`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- CreateTable: CallSession
CREATE TABLE `CallSession` (
    `id` VARCHAR(191) NOT NULL,
    `callerId` VARCHAR(191) NOT NULL,
    `calleeId` VARCHAR(191) NOT NULL,
    `isVideo` BOOLEAN NOT NULL DEFAULT false,
    `status` ENUM('RINGING', 'ACCEPTED', 'REJECTED', 'BUSY', 'ENDED', 'MISSED') NOT NULL DEFAULT 'RINGING',
    `createdAt` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    `endedAt` DATETIME(3) NULL,

    INDEX `CallSession_callerId_status_idx`(`callerId`, `status`),
    INDEX `CallSession_calleeId_status_idx`(`calleeId`, `status`),
    PRIMARY KEY (`id`)
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

-- AddForeignKey
ALTER TABLE `DeletedMessage` ADD CONSTRAINT `DeletedMessage_userId_fkey` FOREIGN KEY (`userId`) REFERENCES `User`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `DeletedMessage` ADD CONSTRAINT `DeletedMessage_messageId_fkey` FOREIGN KEY (`messageId`) REFERENCES `ChatMessage`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `MediaAsset` ADD CONSTRAINT `MediaAsset_ownerId_fkey` FOREIGN KEY (`ownerId`) REFERENCES `User`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `CallSession` ADD CONSTRAINT `CallSession_callerId_fkey` FOREIGN KEY (`callerId`) REFERENCES `User`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE `CallSession` ADD CONSTRAINT `CallSession_calleeId_fkey` FOREIGN KEY (`calleeId`) REFERENCES `User`(`id`) ON DELETE CASCADE ON UPDATE CASCADE;
