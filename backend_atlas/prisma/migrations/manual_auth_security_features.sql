-- Migration: Add auth security features
-- Description: Adds username unique constraint, email verification fields, and password reset fields

-- 1. Make username NOT NULL and UNIQUE (existing NULL values need to be filled first)
UPDATE "User" SET username = email WHERE username IS NULL;
ALTER TABLE "User" ALTER COLUMN "username" SET NOT NULL;
ALTER TABLE "User" ADD CONSTRAINT "User_username_key" UNIQUE ("username");

-- 2. Add email verification fields
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "emailVerified" BOOLEAN DEFAULT false;
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "verificationToken" TEXT;
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "verificationTokenExpiry" TIMESTAMP(3);

-- 3. Add password reset fields
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "passwordResetToken" TEXT;
ALTER TABLE "User" ADD COLUMN IF NOT EXISTS "passwordResetTokenExpiry" TIMESTAMP(3);

-- 4. Mark all existing users as verified (they already had access)
UPDATE "User" SET "emailVerified" = true WHERE "emailVerified" IS NULL OR "emailVerified" = false;
