#!/bin/bash
#===============================================================================
#
#   MALTBOT INTELLIGENCE SUITE - User-Friendly Installation Script
#
#   Target Platform: macOS with Apple Silicon (M1/M2/M3)
#   Interface: Chainlit (ChatGPT-like UI)
#   Author: Senior macOS Systems Architect
#   Version: 2.0.0
#
#   Features:
#   - Native macOS notifications via osascript
#   - Chainlit for professional chat interface
#   - One-click desktop launcher
#   - Comprehensive logging
#
#===============================================================================

#-------------------------------------------------------------------------------
# SECTION 0: CONFIGURATION & LOGGING
#-------------------------------------------------------------------------------

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="$(pwd)/install_log_${TIMESTAMP}.txt"
MALTBOT_DIR="$HOME/.maltbot_env"
TEMP_FILES=()

# Create log file
touch "$LOG_FILE"

# Redirect all output to both terminal and log file
exec > >(tee -a "$LOG_FILE") 2>&1

#-------------------------------------------------------------------------------
# SECTION 1: macOS NATIVE NOTIFICATION FUNCTIONS
#-------------------------------------------------------------------------------

# Display a macOS notification banner
notify() {
    local title="$1"
    local message="$2"
    osascript -e "display notification \"$message\" with title \"$title\" sound name \"Submarine\""
}

# Display a macOS dialog box (blocking)
dialog() {
    local title="$1"
    local message="$2"
    osascript -e "display dialog \"$message\" with title \"$title\" buttons {\"OK\"} default button \"OK\" with icon note"
}

# Display a macOS alert dialog (for errors)
alert_error() {
    local title="$1"
    local message="$2"
    osascript -e "display alert \"$title\" message \"$message\" as critical buttons {\"OK\"} default button \"OK\""
}

# Display a success dialog with option to launch
dialog_success() {
    local title="$1"
    local message="$2"
    osascript -e "display dialog \"$message\" with title \"$title\" buttons {\"Launch Now\", \"Later\"} default button \"Launch Now\" with icon note"
}

#-------------------------------------------------------------------------------
# SECTION 2: FAIL-FAST ARCHITECTURE
#-------------------------------------------------------------------------------

set -e
set -o pipefail

# Cleanup function
cleanup() {
    local exit_code=$?

    echo ""
    echo "==============================================================================="

    if [ $exit_code -ne 0 ]; then
        echo "[CLEANUP] Script failed with exit code: $exit_code"
        echo "[CLEANUP] Removing partially created files..."

        for temp_file in "${TEMP_FILES[@]}"; do
            if [ -e "$temp_file" ]; then
                echo "[CLEANUP] Removing: $temp_file"
                rm -rf "$temp_file"
            fi
        done

        if [ -f "$MALTBOT_DIR/.installing" ]; then
            echo "[CLEANUP] Removing incomplete installation: $MALTBOT_DIR"
            rm -rf "$MALTBOT_DIR"
        fi

        # macOS Error Alert
        alert_error "Maltbot Installation Failed" "An error occurred during installation. Please check the log file at: $LOG_FILE"

        echo ""
        echo "[ERROR] Installation failed. Check log: $LOG_FILE"
    fi

    echo "Ended: $(date)"
    echo "==============================================================================="
}

trap cleanup EXIT INT TERM

#-------------------------------------------------------------------------------
# SECTION 3: UTILITY FUNCTIONS
#-------------------------------------------------------------------------------

print_banner() {
    echo ""
    echo "╔═══════════════════════════════════════════════════════════════════════════╗"
    echo "║                                                                           ║"
    echo "║   ███╗   ███╗ █████╗ ██╗  ████████╗██████╗  ██████╗ ████████╗             ║"
    echo "║   ████╗ ████║██╔══██╗██║  ╚══██╔══╝██╔══██╗██╔═══██╗╚══██╔══╝             ║"
    echo "║   ██╔████╔██║███████║██║     ██║   ██████╔╝██║   ██║   ██║                ║"
    echo "║   ██║╚██╔╝██║██╔══██║██║     ██║   ██╔══██╗██║   ██║   ██║                ║"
    echo "║   ██║ ╚═╝ ██║██║  ██║███████╗██║   ██████╔╝╚██████╔╝   ██║                ║"
    echo "║   ╚═╝     ╚═╝╚═╝  ╚═╝╚══════╝╚═╝   ╚═════╝  ╚═════╝    ╚═╝                ║"
    echo "║                                                                           ║"
    echo "║                    Intelligence Suite Installer v2.0                      ║"
    echo "║                         Powered by Chainlit                               ║"
    echo "║                                                                           ║"
    echo "╚═══════════════════════════════════════════════════════════════════════════╝"
    echo ""
}

print_phase() {
    echo ""
    echo "┏━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓"
    echo "┃  $1"
    echo "┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛"
}

print_step() {
    echo "  ▶ $1"
}

print_ok() {
    echo "  ✓ $1"
}

print_warn() {
    echo "  ⚠ $1"
}

print_fail() {
    echo "  ✗ $1"
}

progress_bar() {
    local current=$1
    local total=$2
    local width=50
    local percentage=$((current * 100 / total))
    local filled=$((current * width / total))
    local empty=$((width - filled))

    printf "\r  ["
    printf "%${filled}s" | tr ' ' '█'
    printf "%${empty}s" | tr ' ' '░'
    printf "] %3d%%" "$percentage"
}

track_temp() {
    TEMP_FILES+=("$1")
}

#-------------------------------------------------------------------------------
# START INSTALLATION
#-------------------------------------------------------------------------------

print_banner

echo "Installation started: $(date)"
echo "Log file: $LOG_FILE"
echo ""

# macOS Notification: Installation Started
notify "Maltbot Installer" "Installation has started. Please wait..."

# Brief pause to let notification show
sleep 1

#-------------------------------------------------------------------------------
# PHASE 1: ENVIRONMENT & PREREQUISITE CHECK
#-------------------------------------------------------------------------------

print_phase "PHASE 1: Environment & Prerequisite Check"

# 1.1 Verify macOS
print_step "Checking operating system..."
if [[ "$(uname)" != "Darwin" ]]; then
    print_fail "This script requires macOS."
    exit 1
fi
print_ok "Running on macOS"

# 1.2 Check macOS version
print_step "Checking macOS version..."
MACOS_VERSION=$(sw_vers -productVersion)
MACOS_MAJOR=$(echo "$MACOS_VERSION" | cut -d'.' -f1)

if [ "$MACOS_MAJOR" -lt 12 ]; then
    print_fail "macOS 12+ required. Found: $MACOS_VERSION"
    exit 1
fi
print_ok "macOS $MACOS_VERSION (Compatible)"

# 1.3 Check architecture
print_step "Checking processor..."
ARCH=$(uname -m)
if [[ "$ARCH" == "arm64" ]]; then
    print_ok "Apple Silicon detected ($ARCH)"
else
    print_warn "Intel processor detected - Performance may vary"
fi

# 1.4 Check Homebrew
print_step "Checking Homebrew..."
if ! command -v brew &> /dev/null; then
    print_warn "Homebrew not found"

    # Use osascript to ask user
    INSTALL_BREW=$(osascript -e 'button returned of (display dialog "Homebrew is required but not installed. Install now?" buttons {"Cancel", "Install"} default button "Install" with icon caution)')

    if [[ "$INSTALL_BREW" == "Install" ]]; then
        print_step "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

        if [[ "$ARCH" == "arm64" ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
        fi
        print_ok "Homebrew installed"
    else
        print_fail "Homebrew is required. Installation cancelled."
        exit 1
    fi
else
    print_ok "Homebrew found"
fi

# 1.5 Check Git
print_step "Checking Git..."
if ! command -v git &> /dev/null; then
    print_step "Installing Git..."
    brew install git --quiet
fi
print_ok "Git: $(git --version | cut -d' ' -f3)"

# 1.6 Check Python 3
print_step "Checking Python 3..."
if ! command -v python3 &> /dev/null; then
    print_step "Installing Python 3..."
    brew install python@3.11 --quiet
fi
print_ok "Python: $(python3 --version | cut -d' ' -f2)"

# 1.7 Check curl
print_step "Checking curl..."
if ! command -v curl &> /dev/null; then
    print_fail "curl is required but not found"
    exit 1
fi
print_ok "curl available"

print_ok "Phase 1 Complete"
notify "Maltbot Installer" "Prerequisites verified. Installing Ollama..."

#-------------------------------------------------------------------------------
# PHASE 2: OLLAMA ENGINE
#-------------------------------------------------------------------------------

print_phase "PHASE 2: Installing Ollama Engine"

# 2.1 Install Ollama
print_step "Installing Ollama..."
if ! command -v ollama &> /dev/null; then
    brew install ollama --quiet
    print_ok "Ollama installed"
else
    print_ok "Ollama already installed"
fi

# 2.2 Start Ollama service
print_step "Starting Ollama service..."
if ! pgrep -x "ollama" > /dev/null; then
    ollama serve &> /dev/null &
    sleep 2
fi

# 2.3 Wait for API
print_step "Waiting for Ollama API..."
MAX_RETRIES=30
RETRY=0

while [ $RETRY -lt $MAX_RETRIES ]; do
    if curl -s http://localhost:11434/api/tags > /dev/null 2>&1; then
        break
    fi
    RETRY=$((RETRY + 1))
    progress_bar $RETRY $MAX_RETRIES
    sleep 1
done
echo ""

if [ $RETRY -ge $MAX_RETRIES ]; then
    print_fail "Ollama API failed to start"
    exit 1
fi
print_ok "Ollama API is live"

# 2.4 Pull models
print_step "Downloading AI models..."
echo ""

MODELS=("llama3" "mistral")

for model in "${MODELS[@]}"; do
    echo "  Pulling $model..."
    notify "Maltbot Installer" "Downloading model: $model"

    if ollama pull "$model" 2>&1 | while read -r line; do
        echo "    $line"
    done; then
        print_ok "$model downloaded"
    else
        print_fail "Failed to download $model"
        exit 1
    fi
    echo ""
done

# 2.5 Verify models
print_step "Verifying models..."
INSTALLED=$(ollama list)

for model in "${MODELS[@]}"; do
    if echo "$INSTALLED" | grep -q "$model"; then
        print_ok "Verified: $model"
    else
        print_fail "Missing: $model"
        exit 1
    fi
done

print_ok "Phase 2 Complete"
notify "Maltbot Installer" "Ollama ready. Setting up Chainlit interface..."

#-------------------------------------------------------------------------------
# PHASE 3: CHAINLIT FRONTEND
#-------------------------------------------------------------------------------

print_phase "PHASE 3: Creating Chainlit Interface"

# 3.1 Create directory
print_step "Creating Maltbot directory..."
mkdir -p "$MALTBOT_DIR"
touch "$MALTBOT_DIR/.installing"
track_temp "$MALTBOT_DIR/.installing"
print_ok "Created: $MALTBOT_DIR"

# 3.2 Create virtual environment
print_step "Creating Python virtual environment..."
python3 -m venv "$MALTBOT_DIR/venv"
print_ok "Virtual environment created"

# 3.3 Activate and upgrade pip
print_step "Setting up Python environment..."
source "$MALTBOT_DIR/venv/bin/activate"
pip install --upgrade pip --quiet
print_ok "pip upgraded"

# 3.4 Create requirements.txt
print_step "Creating requirements.txt..."
cat << 'EOF' > "$MALTBOT_DIR/requirements.txt"
# Maltbot Intelligence Suite - Dependencies
chainlit>=1.0.0
ollama>=0.1.6
python-dotenv>=1.0.0
aiohttp>=3.9.0
EOF
print_ok "requirements.txt created"

# 3.5 Install dependencies
print_step "Installing Python packages..."
pip install -r "$MALTBOT_DIR/requirements.txt" --quiet
print_ok "All packages installed"

# 3.6 Generate Chainlit app.py
print_step "Generating Chainlit application..."

cat << 'CHAINLIT_APP' > "$MALTBOT_DIR/app.py"
"""
Maltbot Intelligence Suite
A professional ChatGPT-like interface powered by Chainlit and Ollama.
"""

import chainlit as cl
import ollama
from typing import AsyncGenerator

# =============================================================================
# CONFIGURATION
# =============================================================================

# Available models (ensure these are pulled via Ollama)
AVAILABLE_MODELS = ["llama3", "mistral"]
DEFAULT_MODEL = "llama3"

# Model descriptions for UI
MODEL_INFO = {
    "llama3": {
        "name": "Llama 3",
        "description": "Meta's latest model - excellent for complex reasoning and analysis",
        "icon": "🦙"
    },
    "mistral": {
        "name": "Mistral",
        "description": "Fast and efficient - great for quick responses",
        "icon": "🌪️"
    }
}

# =============================================================================
# HELPER FUNCTIONS
# =============================================================================

async def stream_ollama_response(model: str, messages: list) -> AsyncGenerator[str, None]:
    """Stream response from Ollama model."""
    try:
        stream = ollama.chat(
            model=model,
            messages=messages,
            stream=True
        )
        for chunk in stream:
            if 'message' in chunk and 'content' in chunk['message']:
                yield chunk['message']['content']
    except Exception as e:
        yield f"\n\n⚠️ Error: {str(e)}"

def get_available_models() -> list:
    """Get list of locally available models."""
    try:
        response = ollama.list()
        installed = [m['name'].split(':')[0] for m in response.get('models', [])]
        return [m for m in AVAILABLE_MODELS if m in installed]
    except Exception:
        return AVAILABLE_MODELS

# =============================================================================
# CHAINLIT EVENT HANDLERS
# =============================================================================

@cl.on_chat_start
async def on_chat_start():
    """Initialize the chat session."""

    # Get available models
    models = get_available_models()

    if not models:
        await cl.Message(
            content="⚠️ **No models found!**\n\nPlease ensure Ollama is running and models are installed:\n```bash\nollama pull llama3\nollama pull mistral\n```"
        ).send()
        return

    # Create model selector settings
    settings = await cl.ChatSettings(
        [
            cl.input_widget.Select(
                id="model",
                label="🤖 AI Model",
                values=models,
                initial_value=models[0] if models else DEFAULT_MODEL,
            ),
            cl.input_widget.Slider(
                id="temperature",
                label="🌡️ Temperature",
                initial=0.7,
                min=0.0,
                max=1.0,
                step=0.1,
            ),
        ]
    ).send()

    # Store initial settings
    cl.user_session.set("model", models[0] if models else DEFAULT_MODEL)
    cl.user_session.set("temperature", 0.7)
    cl.user_session.set("messages", [])

    # Get model info
    current_model = models[0] if models else DEFAULT_MODEL
    info = MODEL_INFO.get(current_model, {"name": current_model, "icon": "🤖", "description": ""})

    # Welcome message
    welcome_msg = f"""# {info['icon']} Welcome to Maltbot Intelligence Suite

**Your private, local AI assistant.**

---

### 🔒 Privacy First
All conversations stay on your Mac. No data leaves your device.

### 🚀 Current Model: **{info['name']}**
{info['description']}

### ⚙️ Settings
Click the **Settings** icon (⚙️) in the header to:
- Switch between AI models
- Adjust response creativity (temperature)

---

**Type a message below to get started!**
"""

    await cl.Message(content=welcome_msg).send()


@cl.on_settings_update
async def on_settings_update(settings):
    """Handle settings changes."""
    cl.user_session.set("model", settings["model"])
    cl.user_session.set("temperature", settings["temperature"])

    info = MODEL_INFO.get(settings["model"], {"name": settings["model"], "icon": "🤖"})

    await cl.Message(
        content=f"{info['icon']} Switched to **{info['name']}** (temperature: {settings['temperature']})"
    ).send()


@cl.on_message
async def on_message(message: cl.Message):
    """Handle incoming user messages."""

    # Get session data
    model = cl.user_session.get("model", DEFAULT_MODEL)
    messages = cl.user_session.get("messages", [])

    # Add user message to history
    messages.append({
        "role": "user",
        "content": message.content
    })

    # Create response message
    response_msg = cl.Message(content="")
    await response_msg.send()

    # Stream the response
    full_response = ""

    async for chunk in stream_ollama_response(model, messages):
        full_response += chunk
        await response_msg.stream_token(chunk)

    # Finalize the message
    await response_msg.update()

    # Add assistant response to history
    messages.append({
        "role": "assistant",
        "content": full_response
    })

    # Update session
    cl.user_session.set("messages", messages)


@cl.on_chat_end
async def on_chat_end():
    """Handle chat session end."""
    # Clear session data
    cl.user_session.set("messages", [])


@cl.on_stop
async def on_stop():
    """Handle stop button click."""
    await cl.Message(content="⏹️ Generation stopped.").send()
CHAINLIT_APP

print_ok "app.py generated"

# 3.7 Create Chainlit config
print_step "Creating Chainlit configuration..."

cat << 'CHAINLIT_CONFIG' > "$MALTBOT_DIR/.chainlit"
[project]
enable_telemetry = false

[UI]
name = "Maltbot"
description = "Your Private AI Assistant"
default_theme = "dark"
github = ""
custom_css = "/public/style.css"

[features]
prompt_playground = false
unsafe_allow_html = true
latex = true

[meta]
generated_by = "Maltbot Installer"
CHAINLIT_CONFIG

# Create custom CSS
mkdir -p "$MALTBOT_DIR/public"

cat << 'CUSTOM_CSS' > "$MALTBOT_DIR/public/style.css"
/* Maltbot Custom Theme */

:root {
    --primary-color: #4F46E5;
    --background-color: #0F172A;
    --surface-color: #1E293B;
    --text-primary: #F1F5F9;
    --text-secondary: #94A3B8;
    --accent-color: #22D3EE;
    --success-color: #10B981;
    --warning-color: #F59E0B;
    --error-color: #EF4444;
}

/* Dark mode overrides */
body {
    background: linear-gradient(135deg, #0F172A 0%, #1E1B4B 100%) !important;
}

/* Chat container */
.cl-chat-container {
    background: transparent !important;
}

/* Message bubbles */
.cl-message {
    border-radius: 16px !important;
    margin: 8px 0 !important;
}

.cl-message-content {
    background: var(--surface-color) !important;
    border: 1px solid rgba(255, 255, 255, 0.1) !important;
    border-radius: 16px !important;
}

/* User messages */
.cl-message.cl-message-user .cl-message-content {
    background: linear-gradient(135deg, #4F46E5 0%, #7C3AED 100%) !important;
    border: none !important;
}

/* Input area */
.cl-chat-input {
    background: var(--surface-color) !important;
    border: 1px solid rgba(255, 255, 255, 0.1) !important;
    border-radius: 16px !important;
}

/* Scrollbar */
::-webkit-scrollbar {
    width: 8px;
}

::-webkit-scrollbar-track {
    background: var(--background-color);
}

::-webkit-scrollbar-thumb {
    background: var(--primary-color);
    border-radius: 4px;
}

/* Code blocks */
pre {
    background: #1E1E2E !important;
    border-radius: 8px !important;
    border: 1px solid rgba(255, 255, 255, 0.1) !important;
}

code {
    color: var(--accent-color) !important;
}

/* Buttons */
button {
    border-radius: 8px !important;
    transition: all 0.2s ease !important;
}

button:hover {
    transform: translateY(-1px) !important;
    box-shadow: 0 4px 12px rgba(79, 70, 229, 0.3) !important;
}

/* Header */
header {
    background: rgba(15, 23, 42, 0.8) !important;
    backdrop-filter: blur(10px) !important;
    border-bottom: 1px solid rgba(255, 255, 255, 0.1) !important;
}

/* Settings panel */
.cl-settings-panel {
    background: var(--surface-color) !important;
    border: 1px solid rgba(255, 255, 255, 0.1) !important;
    border-radius: 16px !important;
}

/* Loading animation */
.cl-loading {
    color: var(--accent-color) !important;
}

/* Welcome message styling */
h1 {
    background: linear-gradient(135deg, #4F46E5, #22D3EE) !important;
    -webkit-background-clip: text !important;
    -webkit-text-fill-color: transparent !important;
    background-clip: text !important;
}
CUSTOM_CSS

print_ok "Chainlit configuration created"

# Deactivate venv
deactivate

print_ok "Phase 3 Complete"
notify "Maltbot Installer" "Interface ready. Creating launcher..."

#-------------------------------------------------------------------------------
# PHASE 4: LAUNCHER & DOCUMENTATION
#-------------------------------------------------------------------------------

print_phase "PHASE 4: Creating Launcher & Documentation"

# 4.1 Create Desktop launcher
print_step "Creating Desktop launcher..."

DESKTOP="$HOME/Desktop"
LAUNCHER="$DESKTOP/Start_Maltbot.command"

cat << 'LAUNCHER_SCRIPT' > "$LAUNCHER"
#!/bin/bash
#===============================================================================
# Maltbot Intelligence Suite - One-Click Launcher
# Runs Chainlit in background and opens browser
#===============================================================================

MALTBOT_DIR="$HOME/.maltbot_env"
PORT=8000
URL="http://localhost:$PORT"

# Hide Terminal window (run minimized)
osascript -e 'tell application "Terminal" to set miniaturized of front window to true' 2>/dev/null &

# Trap to clean up on exit
cleanup() {
    echo "Stopping Maltbot..."
    pkill -f "chainlit run"
    exit 0
}
trap cleanup INT TERM

# Clear screen and show startup message
clear
echo "╔═══════════════════════════════════════════════════════════════╗"
echo "║           🤖 MALTBOT INTELLIGENCE SUITE                       ║"
echo "║                    Starting up...                             ║"
echo "╚═══════════════════════════════════════════════════════════════╝"
echo ""

# Check Ollama
echo "▶ Checking Ollama service..."
if ! pgrep -x "ollama" > /dev/null; then
    echo "  Starting Ollama..."
    ollama serve &> /dev/null &
    sleep 3
fi

# Wait for Ollama API
echo "▶ Waiting for Ollama API..."
for i in {1..20}; do
    if curl -s http://localhost:11434/api/tags > /dev/null 2>&1; then
        echo "  ✓ Ollama is ready"
        break
    fi
    sleep 1
done

# Activate virtual environment
echo "▶ Activating environment..."
source "$MALTBOT_DIR/venv/bin/activate"
echo "  ✓ Environment activated"

# Change to app directory
cd "$MALTBOT_DIR"

# Open browser after short delay
echo "▶ Opening browser..."
(sleep 3 && open "$URL") &

# Start Chainlit
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo "  Maltbot is running at: $URL"
echo "  Press Ctrl+C to stop"
echo "═══════════════════════════════════════════════════════════════"
echo ""

# Run Chainlit with watch mode
chainlit run app.py -w --port $PORT --host 0.0.0.0

# Cleanup on exit
deactivate
LAUNCHER_SCRIPT

chmod +x "$LAUNCHER"
print_ok "Desktop launcher created: $LAUNCHER"

# 4.2 Create README
print_step "Generating documentation..."

cat << 'README_DOC' > "$MALTBOT_DIR/README_MALTBOT.md"
# 🤖 Maltbot Intelligence Suite

## Quick Start

**Double-click `Start_Maltbot.command` on your Desktop**

The app will automatically:
1. Start Ollama service
2. Launch the Chainlit interface
3. Open your browser to http://localhost:8000

---

## Using Maltbot

### Chat Interface
- Type your message and press Enter
- Responses stream in real-time
- Click ⚙️ Settings to change models

### Available Models
| Model | Best For |
|-------|----------|
| 🦙 Llama 3 | Complex reasoning, analysis |
| 🌪️ Mistral | Quick responses, general tasks |

### Settings
- **Model**: Switch between AI models
- **Temperature**: Adjust creativity (0.0 = focused, 1.0 = creative)

---

## Manual Start

```bash
# Start Ollama
ollama serve &

# Activate environment
source ~/.maltbot_env/venv/bin/activate

# Run Chainlit
cd ~/.maltbot_env
chainlit run app.py -w --port 8000
```

---

## Troubleshooting

### Ollama not running
```bash
ollama serve &
```

### Models missing
```bash
ollama pull llama3
ollama pull mistral
```

### Port in use
```bash
# Find process using port 8000
lsof -i :8000

# Kill it
kill -9 <PID>
```

### Reset installation
```bash
rm -rf ~/.maltbot_env
# Re-run setup_maltbot.sh
```

---

## File Locations

| Item | Path |
|------|------|
| Application | `~/.maltbot_env/app.py` |
| Virtual Environment | `~/.maltbot_env/venv/` |
| Launcher | `~/Desktop/Start_Maltbot.command` |
| Ollama Models | `~/.ollama/models/` |

---

## Privacy

✅ 100% Local - No data leaves your Mac
✅ No API keys required
✅ Works offline after setup

---

*Maltbot Intelligence Suite v2.0*
*Powered by Chainlit & Ollama*
README_DOC

print_ok "README_MALTBOT.md created"

# Remove installation marker
rm -f "$MALTBOT_DIR/.installing"

print_ok "Phase 4 Complete"

#-------------------------------------------------------------------------------
# INSTALLATION COMPLETE
#-------------------------------------------------------------------------------

print_phase "INSTALLATION COMPLETE"

echo ""
echo "  ╔═══════════════════════════════════════════════════════════════════════╗"
echo "  ║                                                                       ║"
echo "  ║   🎉 Maltbot Intelligence Suite is ready!                             ║"
echo "  ║                                                                       ║"
echo "  ║   To start:                                                           ║"
echo "  ║   → Double-click 'Start_Maltbot.command' on your Desktop              ║"
echo "  ║                                                                       ║"
echo "  ║   Manual start:                                                       ║"
echo "  ║   → source ~/.maltbot_env/venv/bin/activate                           ║"
echo "  ║   → cd ~/.maltbot_env && chainlit run app.py -w                       ║"
echo "  ║                                                                       ║"
echo "  ╚═══════════════════════════════════════════════════════════════════════╝"
echo ""
echo "  📁 Installation Directory: $MALTBOT_DIR"
echo "  🚀 Desktop Launcher: $LAUNCHER"
echo "  📝 Log File: $LOG_FILE"
echo ""

# macOS Success Dialog
LAUNCH_NOW=$(dialog_success "Maltbot Installation Complete" "Maltbot is ready to use! Click 'Launch Now' to start, or 'Later' to launch manually from your Desktop." 2>&1)

if echo "$LAUNCH_NOW" | grep -q "Launch Now"; then
    echo "Launching Maltbot..."
    open "$LAUNCHER"
fi

echo ""
echo "═══════════════════════════════════════════════════════════════════════════"
echo "  Thank you for installing Maltbot Intelligence Suite!"
echo "═══════════════════════════════════════════════════════════════════════════"
