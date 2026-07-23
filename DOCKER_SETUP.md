# Docker Desktop Setup

## Installation

### Option 1: Homebrew (Recommended)
Run this command in your terminal (you'll be prompted for your password):
```bash
brew install --cask docker
```

### Option 2: Manual Download
1. Visit: https://www.docker.com/products/docker-desktop/
2. Download Docker Desktop for Mac (Apple Silicon or Intel)
3. Open the downloaded `.dmg` file
4. Drag Docker.app to Applications folder
5. Open Docker Desktop from Applications

## Starting Docker Desktop

After installation:

1. **Open Docker Desktop**:
   - Press `Cmd + Space` (Spotlight)
   - Type "Docker"
   - Press Enter

   OR

   - Open Applications folder
   - Double-click Docker.app

2. **Wait for Docker to start**:
   - You'll see a Docker icon in your menu bar
   - Wait until it shows "Docker Desktop is running"
   - This may take 1-2 minutes on first launch

3. **Verify Docker is running**:
   ```bash
   docker ps
   ```
   Should return an empty list (no error).

## Next Steps

Once Docker Desktop is running:

```bash
cd backend
supabase start
```

This will download Docker images and start all Supabase services.
