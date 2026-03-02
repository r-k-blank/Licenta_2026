-- Update localhost URLs to Cloudflare
UPDATE "PostItem" SET "imageUrl" = REPLACE("imageUrl", 'http://localhost:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%localhost:9000%';
UPDATE "User" SET "avatar" = REPLACE("avatar", 'http://localhost:9000', 'https://files.myatlas.xyz') WHERE "avatar" LIKE '%localhost:9000%';
UPDATE "Notification" SET "fromPhoto" = REPLACE("fromPhoto", 'http://localhost:9000', 'https://files.myatlas.xyz') WHERE "fromPhoto" LIKE '%localhost:9000%';
UPDATE "Message" SET "imageUrl" = REPLACE("imageUrl", 'http://localhost:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%localhost:9000%';
