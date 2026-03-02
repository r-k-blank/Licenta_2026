-- Actualizare Postari
UPDATE "PostItem" 
SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "imageUrl" LIKE '%files.myatlas.xyz%';

-- Actualizare Useri (Avatar)
UPDATE "User" 
SET "avatar" = REPLACE("avatar", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "avatar" LIKE '%files.myatlas.xyz%';

-- Actualizare Calatorii (Trips)
UPDATE "Trip" 
SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "imageUrl" LIKE '%files.myatlas.xyz%';

-- Actualizare Activitati
UPDATE "Activity" 
SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "imageUrl" LIKE '%files.myatlas.xyz%';

-- Actualizare Wishlist
UPDATE "WishlistItem" 
SET "imageUrl" = REPLACE("imageUrl", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "imageUrl" LIKE '%files.myatlas.xyz%';

-- Actualizare Notificari
UPDATE "Notification" 
SET "fromPhoto" = REPLACE("fromPhoto", 'https://files.myatlas.xyz', 'http://192.168.1.7:9000') 
WHERE "fromPhoto" LIKE '%files.myatlas.xyz%';