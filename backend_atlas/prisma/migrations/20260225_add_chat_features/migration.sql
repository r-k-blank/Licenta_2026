-- ===============================
-- Chat features: groups, mute, seen-by, edit/forward/voice
-- Safe migration: no table drops
-- ===============================

-- 1) Conversation metadata and optional direct participants
ALTER TABLE "Conversation"
ADD COLUMN IF NOT EXISTS "isGroup" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN IF NOT EXISTS "name" TEXT,
ADD COLUMN IF NOT EXISTS "avatar" TEXT,
ADD COLUMN IF NOT EXISTS "createdById" TEXT;

ALTER TABLE "Conversation"
ALTER COLUMN "participant1Id" DROP NOT NULL,
ALTER COLUMN "participant2Id" DROP NOT NULL;

ALTER TABLE "Conversation" DROP CONSTRAINT IF EXISTS "Conversation_createdById_fkey";
ALTER TABLE "Conversation"
ADD CONSTRAINT "Conversation_createdById_fkey"
FOREIGN KEY ("createdById") REFERENCES "User"("id")
ON DELETE SET NULL ON UPDATE CASCADE;

CREATE INDEX IF NOT EXISTS "Conversation_createdById_idx" ON "Conversation"("createdById");
CREATE INDEX IF NOT EXISTS "Conversation_isGroup_idx" ON "Conversation"("isGroup");

-- 2) Conversation members (used for group chats and read state)
CREATE TABLE IF NOT EXISTS "ConversationMember" (
  "id" TEXT NOT NULL,
  "conversationId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "role" TEXT NOT NULL DEFAULT 'member',
  "joinedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "lastSeenAt" TIMESTAMP(3),
  CONSTRAINT "ConversationMember_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "ConversationMember" DROP CONSTRAINT IF EXISTS "ConversationMember_conversationId_fkey";
ALTER TABLE "ConversationMember"
ADD CONSTRAINT "ConversationMember_conversationId_fkey"
FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "ConversationMember" DROP CONSTRAINT IF EXISTS "ConversationMember_userId_fkey";
ALTER TABLE "ConversationMember"
ADD CONSTRAINT "ConversationMember_userId_fkey"
FOREIGN KEY ("userId") REFERENCES "User"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "ConversationMember" DROP CONSTRAINT IF EXISTS "ConversationMember_conversationId_userId_key";
ALTER TABLE "ConversationMember"
ADD CONSTRAINT "ConversationMember_conversationId_userId_key"
UNIQUE ("conversationId", "userId");

CREATE INDEX IF NOT EXISTS "ConversationMember_conversationId_idx" ON "ConversationMember"("conversationId");
CREATE INDEX IF NOT EXISTS "ConversationMember_userId_idx" ON "ConversationMember"("userId");

-- Backfill legacy 1-to-1 conversations into members table
INSERT INTO "ConversationMember" ("id", "conversationId", "userId", "role", "joinedAt")
SELECT
  CONCAT('legacy-', c."id", '-p1'),
  c."id",
  c."participant1Id",
  'member',
  CURRENT_TIMESTAMP
FROM "Conversation" c
WHERE c."participant1Id" IS NOT NULL
ON CONFLICT ("conversationId", "userId") DO NOTHING;

INSERT INTO "ConversationMember" ("id", "conversationId", "userId", "role", "joinedAt")
SELECT
  CONCAT('legacy-', c."id", '-p2'),
  c."id",
  c."participant2Id",
  'member',
  CURRENT_TIMESTAMP
FROM "Conversation" c
WHERE c."participant2Id" IS NOT NULL
ON CONFLICT ("conversationId", "userId") DO NOTHING;

-- 3) Conversation mute preferences
CREATE TABLE IF NOT EXISTS "ConversationMute" (
  "id" TEXT NOT NULL,
  "conversationId" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "mutedUntil" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ConversationMute_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "ConversationMute" DROP CONSTRAINT IF EXISTS "ConversationMute_conversationId_fkey";
ALTER TABLE "ConversationMute"
ADD CONSTRAINT "ConversationMute_conversationId_fkey"
FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "ConversationMute" DROP CONSTRAINT IF EXISTS "ConversationMute_userId_fkey";
ALTER TABLE "ConversationMute"
ADD CONSTRAINT "ConversationMute_userId_fkey"
FOREIGN KEY ("userId") REFERENCES "User"("id")
ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "ConversationMute" DROP CONSTRAINT IF EXISTS "ConversationMute_conversationId_userId_key";
ALTER TABLE "ConversationMute"
ADD CONSTRAINT "ConversationMute_conversationId_userId_key"
UNIQUE ("conversationId", "userId");

CREATE INDEX IF NOT EXISTS "ConversationMute_userId_idx" ON "ConversationMute"("userId");
CREATE INDEX IF NOT EXISTS "ConversationMute_conversationId_idx" ON "ConversationMute"("conversationId");

-- 4) Message enhancements
ALTER TABLE "Message"
ADD COLUMN IF NOT EXISTS "editedAt" TIMESTAMP(3),
ADD COLUMN IF NOT EXISTS "forwardedFromMessageId" TEXT,
ADD COLUMN IF NOT EXISTS "audioUrl" TEXT,
ADD COLUMN IF NOT EXISTS "durationMs" INTEGER,
ADD COLUMN IF NOT EXISTS "updatedAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE "Message" DROP CONSTRAINT IF EXISTS "Message_forwardedFromMessageId_fkey";
ALTER TABLE "Message"
ADD CONSTRAINT "Message_forwardedFromMessageId_fkey"
FOREIGN KEY ("forwardedFromMessageId") REFERENCES "Message"("id")
ON DELETE SET NULL ON UPDATE CASCADE;

CREATE INDEX IF NOT EXISTS "Message_forwardedFromMessageId_idx" ON "Message"("forwardedFromMessageId");
