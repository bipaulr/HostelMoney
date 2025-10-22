# How to Push Your Code to GitHub

## Step-by-Step Instructions

### 1. Add all files to git
```bash
git add .
```

### 2. Create your first commit
```bash
git commit -m "Initial commit: Payn expense tracking app with Flutter frontend and Node.js backend"
```

### 3. Connect to your GitHub repository
Replace `YOUR_USERNAME` and `YOUR_REPO_NAME` with your actual GitHub username and repository name:

```bash
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git
```

**Example:**
If your GitHub username is `john` and you created a repo called `payn-app`, use:
```bash
git remote add origin https://github.com/john/payn-app.git
```

### 4. Rename branch to main (GitHub's default)
```bash
git branch -M main
```

### 5. Push your code to GitHub
```bash
git push -u origin main
```

You'll be prompted to enter your GitHub credentials.

---

## Complete Command Sequence

Copy and paste these commands one by one (remember to replace YOUR_USERNAME and YOUR_REPO_NAME):

```bash
# Navigate to project directory
cd C:\Users\hp\Desktop\HostelMoney

# Add all files
git add .

# Commit
git commit -m "Initial commit: Payn expense tracking app with Flutter frontend and Node.js backend"

# Connect to GitHub (REPLACE WITH YOUR REPO URL!)
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPO_NAME.git

# Rename branch to main
git branch -M main

# Push to GitHub
git push -u origin main
```

---

## What Repository URL Should You Use?

1. Go to your GitHub repository page
2. Click the green **"Code"** button
3. Copy the HTTPS URL (it will look like: `https://github.com/username/repo-name.git`)
4. Use that in the `git remote add origin` command

---

## If You Get Authentication Errors

GitHub no longer accepts password authentication. You'll need to use a **Personal Access Token (PAT)**:

### Creating a Personal Access Token:

1. Go to GitHub → Settings → Developer settings → Personal access tokens → Tokens (classic)
2. Click "Generate new token (classic)"
3. Give it a name like "Payn App"
4. Select scopes: Check **"repo"** (full control of private repositories)
5. Click "Generate token"
6. **COPY THE TOKEN** (you won't see it again!)

### When pushing, use:
- **Username**: Your GitHub username
- **Password**: Paste your Personal Access Token (NOT your GitHub password)

---

## Verify Your Upload

After pushing, go to your GitHub repository page and refresh. You should see:
- All your code files
- README.md displayed on the main page
- Folder structure (payn/ and payn_frontend/)

---

## Future Updates

After the initial push, to update your repository:

```bash
# Add changed files
git add .

# Commit with a message describing what you changed
git commit -m "Description of changes"

# Push to GitHub
git push
```

---

## Need Help?

If you encounter any errors, let me know the error message and I can help you troubleshoot!
