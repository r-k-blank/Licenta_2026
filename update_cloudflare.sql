-- Update all image URLs to use Cloudflare Tunnel
UPDATE "PostItem" SET "imageUrl" = REPLACE("imageUrl", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%192.168.1.7:9000%';
UPDATE "User" SET "avatar" = REPLACE("avatar", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "avatar" LIKE '%192.168.1.7:9000%';
UPDATE "Trip" SET "imageUrl" = REPLACE("imageUrl", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%192.168.1.7:9000%';
UPDATE "Activity" SET "imageUrl" = REPLACE("imageUrl", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%192.168.1.7:9000%';
UPDATE "WishlistItem" SET "imageUrl" = REPLACE("imageUrl", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%192.168.1.7:9000%';
UPDATE "Notification" SET "fromPhoto" = REPLACE("fromPhoto", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "fromPhoto" LIKE '%192.168.1.7:9000%';
UPDATE "Message" SET "imageUrl" = REPLACE("imageUrl", 'http://192.168.1.7:9000', 'https://files.myatlas.xyz') WHERE "imageUrl" LIKE '%192.168.1.7:9000%';
