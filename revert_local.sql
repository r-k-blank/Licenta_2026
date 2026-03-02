UPDATE "PostItem" SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "User" SET "avatar" = REPLACE("avatar", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "Trip" SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "Activity" SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "WishlistItem" SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "Notification" SET "fromPhoto" = REPLACE("fromPhoto", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');
UPDATE "Message" SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000');