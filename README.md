# 🚀 ATLAS Backend

Backend NestJS pentru aplicația ATLAS - platformă socială de călătorii.

## 🛠️ Tehnologii

- **NestJS** - Framework Node.js
- **PostgreSQL + PostGIS** - Bază de date cu suport geospațial
- **Prisma ORM** - Object-Relational Mapping
- **MinIO** - Storage S3-compatible pentru imagini
- **JWT** - Autentificare cu tokens
- **OSM Data** - Date OpenStreetMap

## 📦 Instalare

```bash
# Instalare dependențe
npm install

# Configurare .env (copiază din .env.example)
cp .env.example .env

# Migrare bază de date
npx prisma db push

# Pornire în development
npm run start:dev
```

## 🐳 Docker Services

```bash
# Din directorul părinte
docker-compose up -d
```

Servicii incluse:
- PostgreSQL + PostGIS (port 5432)
- MinIO (port 9000, console: 9001)

## 📡 API Endpoints

### Auth
- `POST /auth/signup` - Înregistrare
- `POST /auth/signin` - Autentificare

### Users
- `GET /users/me` - Profil curent
- `PATCH /users/me` - Actualizare profil
- `GET /users/search` - Căutare utilizatori
- `POST /users/:id/follow` - Follow
- `DELETE /users/:id/follow` - Unfollow

### Posts
- `GET /posts/feed` - Feed comunitate
- `GET /posts/trending` - Postări trending
- `POST /posts` - Creare postare
- `POST /posts/:id/like` - Like
- `DELETE /posts/:id/like` - Unlike

### Trips
- `GET /trips` - Lista călătorii
- `POST /trips` - Creare călătorie
- `GET /trips/wishlist/items` - Wishlist

### Notifications
- `GET /notifications` - Lista notificări
- `POST /notifications/:id/read` - Marcare citită

### Places
- `GET /places/search` - Căutare locații OSM

### Upload
- `POST /upload` - Upload imagine

## 👨‍💻 Autor

Proiect de licență - 2026
