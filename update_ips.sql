UPDATE PostItem
SET image = REPLACE(image, 'https://files.myatlas.xyz', 'http://192.168.1.7:9000')
WHERE image LIKE 'https://files.myatlas.xyz%';