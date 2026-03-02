-- Add hashtags to posts
ALTER TABLE "Post"
ADD COLUMN IF NOT EXISTS "hashtags" TEXT[] DEFAULT ARRAY[]::TEXT[];

-- Saved posts
CREATE TABLE IF NOT EXISTS "SavedPost" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "postId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "SavedPost_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "SavedPost" DROP CONSTRAINT IF EXISTS "SavedPost_userId_fkey";
ALTER TABLE "SavedPost"
ADD CONSTRAINT "SavedPost_userId_fkey"
FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SavedPost" DROP CONSTRAINT IF EXISTS "SavedPost_postId_fkey";
ALTER TABLE "SavedPost"
ADD CONSTRAINT "SavedPost_postId_fkey"
FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "SavedPost" DROP CONSTRAINT IF EXISTS "SavedPost_userId_postId_key";
ALTER TABLE "SavedPost"
ADD CONSTRAINT "SavedPost_userId_postId_key" UNIQUE ("userId", "postId");

CREATE INDEX IF NOT EXISTS "SavedPost_userId_idx" ON "SavedPost"("userId");
CREATE INDEX IF NOT EXISTS "SavedPost_postId_idx" ON "SavedPost"("postId");

-- Content reports
CREATE TABLE IF NOT EXISTS "Report" (
  "id" TEXT NOT NULL,
  "reason" TEXT NOT NULL,
  "details" TEXT,
  "status" TEXT NOT NULL DEFAULT 'pending',
  "reporterId" TEXT NOT NULL,
  "postId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "Report_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "Report" DROP CONSTRAINT IF EXISTS "Report_reporterId_fkey";
ALTER TABLE "Report"
ADD CONSTRAINT "Report_reporterId_fkey"
FOREIGN KEY ("reporterId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Report" DROP CONSTRAINT IF EXISTS "Report_postId_fkey";
ALTER TABLE "Report"
ADD CONSTRAINT "Report_postId_fkey"
FOREIGN KEY ("postId") REFERENCES "Post"("id") ON DELETE CASCADE ON UPDATE CASCADE;

CREATE INDEX IF NOT EXISTS "Report_postId_idx" ON "Report"("postId");
CREATE INDEX IF NOT EXISTS "Report_reporterId_idx" ON "Report"("reporterId");
CREATE INDEX IF NOT EXISTS "Report_status_idx" ON "Report"("status");

-- Block relations
CREATE TABLE IF NOT EXISTS "Block" (
  "id" TEXT NOT NULL,
  "blockerId" TEXT NOT NULL,
  "blockedId" TEXT NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "Block_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "Block" DROP CONSTRAINT IF EXISTS "Block_blockerId_fkey";
ALTER TABLE "Block"
ADD CONSTRAINT "Block_blockerId_fkey"
FOREIGN KEY ("blockerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Block" DROP CONSTRAINT IF EXISTS "Block_blockedId_fkey";
ALTER TABLE "Block"
ADD CONSTRAINT "Block_blockedId_fkey"
FOREIGN KEY ("blockedId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

ALTER TABLE "Block" DROP CONSTRAINT IF EXISTS "Block_blockerId_blockedId_key";
ALTER TABLE "Block"
ADD CONSTRAINT "Block_blockerId_blockedId_key" UNIQUE ("blockerId", "blockedId");

CREATE INDEX IF NOT EXISTS "Block_blockerId_idx" ON "Block"("blockerId");
CREATE INDEX IF NOT EXISTS "Block_blockedId_idx" ON "Block"("blockedId");
