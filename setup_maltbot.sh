#!/bin/bash
#===============================================================================
#
#   MALTBOT INTELLIGENCE SUITE - Bulletproof Installation Script
#
#   Target Platform: macOS with Apple Silicon (M1/M2/M3)
#   Author: SRE Automation Suite
#   Version: 1.0.0
#
#   This script installs and configures a local Multi-LLM Chatbot powered by
#   Ollama with a Streamlit frontend interface.
#
#===============================================================================

#-------------------------------------------------------------------------------
# SECTION 0: BLACK BOX LOGGING SYSTEM
#-------------------------------------------------------------------------------

# Create timestamped log file BEFORE anything else
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="$(pwd)/install_log_${TIMESTAMP}.txt"
MALTBOT_DIR="$HOME/.maltbot_env"
TEMP_FILES=()

# Touch the log file to ensure it exists
touch "$LOG_FILE"

# Redirect all output (stdout and stderr) to both terminal and log file
exec > >(tee -a "$LOG_FILE") 2>&1

echo "==============================================================================="
echo "  MALTBOT INTELLIGENCE SUITE - Installation Log"
echo "  Started: $(date)"
echo "  Log File: $LOG_FILE"
echo "==============================================================================="
echo ""

#-------------------------------------------------------------------------------
# SECTION 1: FAIL-FAST ARCHITECTURE
#-------------------------------------------------------------------------------

# Exit immediately if any command fails
set -e

# Enable pipefail to catch errors in pipelines
set -o pipefail

# Cleanup function - removes partial downloads and temporary files on failure
cleanup() {
    local exit_code=$?

    echo ""
    echo "==============================================================================="

    if [ $exit_code -ne 0 ]; then
        echo "  [CLEANUP] Script failed with exit code: $exit_code"
        echo "  [CLEANUP] Removing partially downloaded/created files..."

        # Remove any tracked temporary files
        for temp_file in "${TEMP_FILES[@]}"; do
            if [ -e "$temp_file" ]; then
                echo "  [CLEANUP] Removing: $temp_file"
                rm -rf "$temp_file"
            fi
        done

        # If maltbot directory was being created and is incomplete, remove it
        if [ -f "$MALTBOT_DIR/.installing" ]; then
            echo "  [CLEANUP] Removing incomplete installation directory: $MALTBOT_DIR"
            rm -rf "$MALTBOT_DIR"
        fi

        echo ""
        echo "  [ERROR] Installation failed. Please check the log file for details:"
        echo "          $LOG_FILE"
        echo ""
        echo "  Common troubleshooting steps:"
        echo "    1. Ensure you have a stable internet connection"
        echo "    2. Check available disk space (df -h)"
        echo "    3. Verify Xcode Command Line Tools: xcode-select --install"
        echo "    4. Re-run this script after fixing any reported issues"
    else
        echo "  [SUCCESS] Installation completed successfully!"
    fi

    echo "  Ended: $(date)"
    echo "==============================================================================="
}

# Set trap to call cleanup on EXIT, INT (Ctrl+C), TERM, and ERR
trap cleanup EXIT INT TERM

#-------------------------------------------------------------------------------
# UTILITY FUNCTIONS
#-------------------------------------------------------------------------------

print_header() {
    echo ""
    echo "┌─────────────────────────────────────────────────────────────────────────────┐"
    echo "│ $1"
    echo "└─────────────────────────────────────────────────────────────────────────────┘"
}

print_step() {
    echo "  ➤ $1"
}

print_success() {
    echo "  ✓ $1"
}

print_warning() {
    echo "  ⚠ $1"
}

print_error() {
    echo "  ✗ $1"
}

track_temp_file() {
    TEMP_FILES+=("$1")
}

#-------------------------------------------------------------------------------
# PHASE 1: ENVIRONMENT & DEPENDENCY AUDIT
#-------------------------------------------------------------------------------

print_header "PHASE 1: Environment & Dependency Audit"

# 1.1 Verify we're running on macOS
print_step "Checking operating system..."
if [[ "$(uname)" != "Darwin" ]]; then
    print_error "This script is designed for macOS only."
    print_error "Detected OS: $(uname)"
    exit 1
fi
print_success "Running on macOS"

# 1.2 Check macOS version compatibility (minimum macOS 12 Monterey for M1 optimization)
print_step "Verifying macOS version compatibility..."
MACOS_VERSION=$(sw_vers -productVersion)
MACOS_MAJOR=$(echo "$MACOS_VERSION" | cut -d'.' -f1)

if [ "$MACOS_MAJOR" -lt 12 ]; then
    print_error "macOS version $MACOS_VERSION is not supported."
    print_error "Minimum required: macOS 12 (Monterey) for Apple Silicon optimization."
    exit 1
fi
print_success "macOS $MACOS_VERSION is compatible"

# 1.3 Verify Apple Silicon architecture
print_step "Checking processor architecture..."
ARCH=$(uname -m)
if [[ "$ARCH" == "arm64" ]]; then
    print_success "Apple Silicon ($ARCH) detected - Native performance enabled"
else
    print_warning "Intel processor ($ARCH) detected - Performance may be reduced"
    print_warning "This script is optimized for Apple Silicon (M1/M2/M3)"
fi

# 1.4 Check for Homebrew
print_step "Checking for Homebrew package manager..."
if ! command -v brew &> /dev/null; then
    print_warning "Homebrew is not installed."
    echo ""
    read -p "  Would you like to install Homebrew now? (y/n): " -n 1 -r
    echo ""

    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_step "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

        # Add Homebrew to PATH for Apple Silicon
        if [[ "$ARCH" == "arm64" ]]; then
            echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
            eval "$(/opt/homebrew/bin/brew shellenv)"
        fi

        print_success "Homebrew installed successfully"
    else
        print_error "Homebrew is required for this installation."
        print_error "Please install Homebrew manually: https://brew.sh"
        exit 1
    fi
else
    BREW_VERSION=$(brew --version | head -n1)
    print_success "Homebrew found: $BREW_VERSION"
fi

# 1.5 Check for Git
print_step "Checking for Git..."
if ! command -v git &> /dev/null; then
    print_warning "Git not found. Installing via Homebrew..."
    brew install git
fi
GIT_VERSION=$(git --version)
print_success "Git found: $GIT_VERSION"

# 1.6 Check for Python 3
print_step "Checking for Python 3..."
if ! command -v python3 &> /dev/null; then
    print_warning "Python 3 not found. Installing via Homebrew..."
    brew install python@3.11
fi
PYTHON_VERSION=$(python3 --version)
print_success "Python found: $PYTHON_VERSION"

# 1.7 Check for curl
print_step "Checking for curl..."
if ! command -v curl &> /dev/null; then
    print_error "curl is not installed and is required."
    print_error "Please install curl: brew install curl"
    exit 1
fi
print_success "curl found: $(curl --version | head -n1)"

# 1.8 Check available disk space (need at least 20GB for models)
print_step "Checking available disk space..."
AVAILABLE_SPACE=$(df -g "$HOME" | awk 'NR==2 {print $4}')
if [ "$AVAILABLE_SPACE" -lt 20 ]; then
    print_warning "Low disk space: ${AVAILABLE_SPACE}GB available"
    print_warning "Recommended: At least 20GB for LLM models"
    read -p "  Continue anyway? (y/n): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
else
    print_success "Disk space: ${AVAILABLE_SPACE}GB available"
fi

echo ""
print_success "Phase 1 Complete: All dependencies verified"

#-------------------------------------------------------------------------------
# PHASE 2: THE ENGINE (OLLAMA)
#-------------------------------------------------------------------------------

print_header "PHASE 2: Installing The Engine (Ollama)"

# 2.1 Install Ollama via Homebrew
print_step "Installing Ollama via Homebrew..."
if ! command -v ollama &> /dev/null; then
    brew install ollama
    print_success "Ollama installed successfully"
else
    print_success "Ollama already installed: $(ollama --version 2>/dev/null || echo 'version check unavailable')"
fi

# 2.2 Start Ollama service in background
print_step "Starting Ollama service..."

# Check if Ollama is already running
if pgrep -x "ollama" > /dev/null; then
    print_success "Ollama service is already running"
else
    # Start Ollama serve in background
    ollama serve &> /dev/null &
    OLLAMA_PID=$!
    print_step "Ollama service started (PID: $OLLAMA_PID)"
fi

# 2.3 Wait for Ollama API to be ready (with timeout)
print_step "Waiting for Ollama API to become available..."
MAX_RETRIES=30
RETRY_COUNT=0
API_READY=false

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    if curl -s http://localhost:11434/api/tags > /dev/null 2>&1; then
        API_READY=true
        break
    fi

    RETRY_COUNT=$((RETRY_COUNT + 1))
    echo "    Attempt $RETRY_COUNT/$MAX_RETRIES - Waiting for API..."
    sleep 2
done

if [ "$API_READY" = false ]; then
    print_error "Ollama API failed to start after $MAX_RETRIES attempts"
    print_error "Please try starting Ollama manually: ollama serve"
    exit 1
fi

print_success "Ollama API is live at http://localhost:11434"

# 2.4 Pull required models
print_step "Downloading LLM models (this may take a while)..."

declare -A MODELS=(
    ["llama3"]="Primary reasoning model - 4.7GB"
    ["mistral"]="Fast inference model - 4.1GB"
    ["nomic-embed-text"]="RAG embedding model - 274MB"
)

for model in "${!MODELS[@]}"; do
    echo ""
    print_step "Pulling $model (${MODELS[$model]})..."

    if ollama pull "$model"; then
        print_success "$model downloaded successfully"
    else
        print_error "Failed to download $model"
        exit 1
    fi
done

# 2.5 Integrity check - verify all models are available
print_step "Running model integrity check..."
echo ""

INSTALLED_MODELS=$(ollama list)
echo "  Installed models:"
echo "$INSTALLED_MODELS" | sed 's/^/    /'
echo ""

MODELS_VERIFIED=true
for model in "${!MODELS[@]}"; do
    if echo "$INSTALLED_MODELS" | grep -q "$model"; then
        print_success "Verified: $model"
    else
        print_error "Missing: $model"
        MODELS_VERIFIED=false
    fi
done

if [ "$MODELS_VERIFIED" = false ]; then
    print_error "Model integrity check failed. Some models are missing."
    exit 1
fi

echo ""
print_success "Phase 2 Complete: Ollama engine ready with all models"

#-------------------------------------------------------------------------------
# PHASE 3: THE FRONTEND (MALTBOT INTERFACE)
#-------------------------------------------------------------------------------

print_header "PHASE 3: Creating The Frontend (Maltbot Interface)"

# 3.1 Create hidden directory for Maltbot
print_step "Creating Maltbot environment directory..."
mkdir -p "$MALTBOT_DIR"

# Create installation marker (removed on success)
touch "$MALTBOT_DIR/.installing"
track_temp_file "$MALTBOT_DIR/.installing"

print_success "Created: $MALTBOT_DIR"

# 3.2 Create Python virtual environment
print_step "Creating Python virtual environment..."
python3 -m venv "$MALTBOT_DIR/venv"
print_success "Virtual environment created"

# 3.3 Activate venv and upgrade pip
print_step "Activating virtual environment and upgrading pip..."
source "$MALTBOT_DIR/venv/bin/activate"
pip install --upgrade pip --quiet
print_success "pip upgraded to $(pip --version | awk '{print $2}')"

# 3.4 Create requirements.txt
print_step "Creating requirements.txt..."
cat << 'EOF' > "$MALTBOT_DIR/requirements.txt"
# Maltbot Intelligence Suite - Python Dependencies
# Generated by setup_maltbot.sh

# Web Framework
streamlit>=1.28.0

# LLM Integration
langchain>=0.1.0
langchain-community>=0.0.10
ollama>=0.1.6

# Utilities
python-dotenv>=1.0.0
EOF
print_success "requirements.txt created"

# 3.5 Install Python dependencies
print_step "Installing Python dependencies (this may take a few minutes)..."
pip install -r "$MALTBOT_DIR/requirements.txt" --quiet
print_success "All Python dependencies installed"

# 3.6 Generate the Streamlit application (app.py)
print_step "Generating Maltbot Streamlit application..."

cat << 'APPEOF' > "$MALTBOT_DIR/app.py"
"""
Maltbot Intelligence Suite - Multi-LLM Chat Interface
A modern, dark-mode Streamlit application for local LLM interaction.
"""

import streamlit as st
import ollama
from datetime import datetime
import json

# =============================================================================
# PAGE CONFIGURATION
# =============================================================================

st.set_page_config(
    page_title="Maltbot Intelligence Suite",
    page_icon="🤖",
    layout="wide",
    initial_sidebar_state="expanded"
)

# =============================================================================
# CUSTOM CSS - DARK MODE STYLING
# =============================================================================

st.markdown("""
<style>
    /* Main app background */
    .stApp {
        background: linear-gradient(135deg, #1a1a2e 0%, #16213e 50%, #0f3460 100%);
    }

    /* Sidebar styling */
    [data-testid="stSidebar"] {
        background: linear-gradient(180deg, #1a1a2e 0%, #0d1b2a 100%);
        border-right: 1px solid #3d5a80;
    }

    /* Chat message containers */
    .stChatMessage {
        background-color: rgba(255, 255, 255, 0.05);
        border-radius: 15px;
        padding: 10px;
        margin: 5px 0;
        border: 1px solid rgba(255, 255, 255, 0.1);
    }

    /* User message */
    [data-testid="stChatMessageContent"]:has(.user-message) {
        background: linear-gradient(135deg, #3d5a80 0%, #293241 100%);
    }

    /* Headers */
    h1, h2, h3 {
        color: #e0e1dd !important;
        font-family: 'SF Pro Display', -apple-system, BlinkMacSystemFont, sans-serif;
    }

    /* Text */
    p, span, label {
        color: #e0e1dd !important;
    }

    /* Selectbox and inputs */
    .stSelectbox > div > div {
        background-color: #293241;
        color: #e0e1dd;
        border: 1px solid #3d5a80;
        border-radius: 10px;
    }

    /* Buttons */
    .stButton > button {
        background: linear-gradient(135deg, #e63946 0%, #d62839 100%);
        color: white;
        border: none;
        border-radius: 10px;
        padding: 10px 20px;
        font-weight: 600;
        transition: all 0.3s ease;
    }

    .stButton > button:hover {
        background: linear-gradient(135deg, #f72c3b 0%, #e63946 100%);
        box-shadow: 0 4px 15px rgba(230, 57, 70, 0.4);
        transform: translateY(-2px);
    }

    /* Metric cards */
    [data-testid="stMetricValue"] {
        color: #4ecdc4 !important;
        font-size: 1.5rem !important;
    }

    [data-testid="stMetricLabel"] {
        color: #98c1d9 !important;
    }

    /* Chat input */
    .stChatInputContainer {
        background-color: #293241;
        border-radius: 15px;
        border: 1px solid #3d5a80;
    }

    /* Divider */
    hr {
        border-color: #3d5a80;
    }

    /* Code blocks */
    code {
        background-color: #293241 !important;
        color: #4ecdc4 !important;
        border-radius: 5px;
        padding: 2px 6px;
    }

    /* Scrollbar */
    ::-webkit-scrollbar {
        width: 8px;
        height: 8px;
    }

    ::-webkit-scrollbar-track {
        background: #1a1a2e;
    }

    ::-webkit-scrollbar-thumb {
        background: #3d5a80;
        border-radius: 4px;
    }

    ::-webkit-scrollbar-thumb:hover {
        background: #4ecdc4;
    }

    /* Info boxes */
    .stAlert {
        background-color: rgba(78, 205, 196, 0.1);
        border: 1px solid #4ecdc4;
        border-radius: 10px;
    }

    /* Model status indicator */
    .model-status {
        display: inline-block;
        width: 10px;
        height: 10px;
        border-radius: 50%;
        margin-right: 8px;
        animation: pulse 2s infinite;
    }

    .model-status.online {
        background-color: #4ecdc4;
        box-shadow: 0 0 10px #4ecdc4;
    }

    @keyframes pulse {
        0% { opacity: 1; }
        50% { opacity: 0.5; }
        100% { opacity: 1; }
    }
</style>
""", unsafe_allow_html=True)

# =============================================================================
# HELPER FUNCTIONS
# =============================================================================

def get_available_models():
    """Fetch list of available models from Ollama."""
    try:
        models = ollama.list()
        return [model['name'].split(':')[0] for model in models.get('models', [])]
    except Exception as e:
        st.error(f"Failed to connect to Ollama: {e}")
        return []

def check_ollama_status():
    """Check if Ollama service is running."""
    try:
        ollama.list()
        return True
    except Exception:
        return False

def stream_response(model: str, messages: list):
    """Stream response from Ollama model."""
    try:
        stream = ollama.chat(
            model=model,
            messages=messages,
            stream=True
        )
        for chunk in stream:
            yield chunk['message']['content']
    except Exception as e:
        yield f"Error: {str(e)}"

def get_model_info(model_name: str) -> dict:
    """Get detailed information about a model."""
    model_details = {
        "llama3": {
            "description": "Meta's Llama 3 - Excellent for complex reasoning and analysis",
            "best_for": "Logic, Analysis, Code Generation",
            "parameters": "8B",
            "speed": "⚡⚡⚡"
        },
        "mistral": {
            "description": "Mistral AI's flagship model - Fast and efficient",
            "best_for": "Quick responses, General tasks",
            "parameters": "7B",
            "speed": "⚡⚡⚡⚡⚡"
        },
        "nomic-embed-text": {
            "description": "Nomic's embedding model for RAG applications",
            "best_for": "Document embedding, Semantic search",
            "parameters": "137M",
            "speed": "⚡⚡⚡⚡⚡"
        }
    }
    return model_details.get(model_name, {
        "description": "Custom model",
        "best_for": "General use",
        "parameters": "Unknown",
        "speed": "⚡⚡⚡"
    })

# =============================================================================
# SESSION STATE INITIALIZATION
# =============================================================================

if "messages" not in st.session_state:
    st.session_state.messages = []

if "selected_model" not in st.session_state:
    st.session_state.selected_model = "llama3"

if "total_tokens" not in st.session_state:
    st.session_state.total_tokens = 0

if "conversation_count" not in st.session_state:
    st.session_state.conversation_count = 0

# =============================================================================
# SIDEBAR
# =============================================================================

with st.sidebar:
    st.markdown("# 🤖 Maltbot")
    st.markdown("### Intelligence Suite")
    st.markdown("---")

    # Ollama Status
    ollama_online = check_ollama_status()
    status_color = "online" if ollama_online else "offline"
    status_text = "Online" if ollama_online else "Offline"

    st.markdown(f"""
        <div style="display: flex; align-items: center; margin-bottom: 20px;">
            <span class="model-status {status_color}"></span>
            <span style="color: {'#4ecdc4' if ollama_online else '#e63946'}; font-weight: 600;">
                Ollama: {status_text}
            </span>
        </div>
    """, unsafe_allow_html=True)

    if not ollama_online:
        st.error("⚠️ Ollama is not running. Please start it with: `ollama serve`")
        st.stop()

    # Model Selection
    st.markdown("### 🎯 Model Selection")
    available_models = get_available_models()

    if available_models:
        # Prioritize our installed models
        priority_models = ["llama3", "mistral", "nomic-embed-text"]
        sorted_models = [m for m in priority_models if m in available_models]
        sorted_models.extend([m for m in available_models if m not in priority_models])

        selected = st.selectbox(
            "Choose your AI model:",
            sorted_models,
            index=0 if sorted_models else 0,
            key="model_selector"
        )
        st.session_state.selected_model = selected

        # Model Info Card
        model_info = get_model_info(selected)
        st.markdown(f"""
            <div style="background: rgba(255,255,255,0.05); padding: 15px; border-radius: 10px; margin-top: 10px;">
                <p style="font-size: 0.9em; margin-bottom: 8px;">{model_info['description']}</p>
                <p style="font-size: 0.8em; color: #98c1d9;">
                    <strong>Best for:</strong> {model_info['best_for']}<br>
                    <strong>Parameters:</strong> {model_info['parameters']}<br>
                    <strong>Speed:</strong> {model_info['speed']}
                </p>
            </div>
        """, unsafe_allow_html=True)
    else:
        st.error("No models found. Please pull models using: `ollama pull llama3`")

    st.markdown("---")

    # Session Statistics
    st.markdown("### 📊 Session Stats")
    col1, col2 = st.columns(2)
    with col1:
        st.metric("Messages", len(st.session_state.messages))
    with col2:
        st.metric("Conversations", st.session_state.conversation_count)

    st.markdown("---")

    # Actions
    st.markdown("### ⚙️ Actions")

    if st.button("🗑️ Clear Chat", use_container_width=True):
        st.session_state.messages = []
        st.session_state.conversation_count += 1
        st.rerun()

    if st.button("📋 Export Chat", use_container_width=True):
        if st.session_state.messages:
            export_data = {
                "timestamp": datetime.now().isoformat(),
                "model": st.session_state.selected_model,
                "messages": st.session_state.messages
            }
            st.download_button(
                label="💾 Download JSON",
                data=json.dumps(export_data, indent=2),
                file_name=f"maltbot_chat_{datetime.now().strftime('%Y%m%d_%H%M%S')}.json",
                mime="application/json"
            )
        else:
            st.info("No messages to export")

    st.markdown("---")

    # Footer
    st.markdown("""
        <div style="text-align: center; padding: 10px; color: #98c1d9; font-size: 0.8em;">
            <p>Maltbot Intelligence Suite v1.0</p>
            <p>Powered by Ollama & Streamlit</p>
            <p>Running locally on Apple Silicon 🍎</p>
        </div>
    """, unsafe_allow_html=True)

# =============================================================================
# MAIN CHAT INTERFACE
# =============================================================================

# Header
st.markdown("""
    <div style="text-align: center; padding: 20px 0;">
        <h1 style="font-size: 2.5em; margin-bottom: 0;">🤖 Maltbot Intelligence Suite</h1>
        <p style="color: #98c1d9; font-size: 1.1em;">Your Private, Local AI Assistant</p>
    </div>
""", unsafe_allow_html=True)

# Welcome message if no chat history
if not st.session_state.messages:
    st.markdown("""
        <div style="background: rgba(255,255,255,0.03); padding: 30px; border-radius: 15px; text-align: center; margin: 20px 0;">
            <h3>👋 Welcome to Maltbot!</h3>
            <p style="color: #98c1d9; margin-top: 15px;">
                Your conversations are 100% private - everything runs locally on your Mac.
            </p>
            <p style="color: #98c1d9; margin-top: 10px;">
                Select a model from the sidebar and start chatting below.
            </p>
            <div style="display: flex; justify-content: center; gap: 20px; margin-top: 20px; flex-wrap: wrap;">
                <div style="background: rgba(78,205,196,0.1); padding: 15px 20px; border-radius: 10px; border: 1px solid #4ecdc4;">
                    <strong>🧠 llama3</strong><br>
                    <span style="font-size: 0.85em;">Complex reasoning</span>
                </div>
                <div style="background: rgba(230,57,70,0.1); padding: 15px 20px; border-radius: 10px; border: 1px solid #e63946;">
                    <strong>⚡ mistral</strong><br>
                    <span style="font-size: 0.85em;">Fast responses</span>
                </div>
                <div style="background: rgba(152,193,217,0.1); padding: 15px 20px; border-radius: 10px; border: 1px solid #98c1d9;">
                    <strong>📚 nomic-embed</strong><br>
                    <span style="font-size: 0.85em;">Document RAG</span>
                </div>
            </div>
        </div>
    """, unsafe_allow_html=True)

# Display chat history
for message in st.session_state.messages:
    with st.chat_message(message["role"]):
        st.markdown(message["content"])

# Chat input
if prompt := st.chat_input("Type your message here..."):
    # Add user message
    st.session_state.messages.append({"role": "user", "content": prompt})

    with st.chat_message("user"):
        st.markdown(prompt)

    # Generate and display assistant response
    with st.chat_message("assistant"):
        # Prepare messages for Ollama
        ollama_messages = [
            {"role": m["role"], "content": m["content"]}
            for m in st.session_state.messages
        ]

        # Stream response
        response = st.write_stream(
            stream_response(st.session_state.selected_model, ollama_messages)
        )

        # Save assistant response
        st.session_state.messages.append({"role": "assistant", "content": response})

# =============================================================================
# FOOTER
# =============================================================================

st.markdown("---")
st.markdown("""
    <div style="text-align: center; padding: 10px; color: #98c1d9; font-size: 0.85em;">
        <p>🔒 All data stays on your device • No internet required for inference</p>
        <p>Current Model: <strong style="color: #4ecdc4;">{}</strong></p>
    </div>
""".format(st.session_state.selected_model), unsafe_allow_html=True)
APPEOF

print_success "app.py generated successfully"

# Deactivate venv (will be activated by launcher)
deactivate

echo ""
print_success "Phase 3 Complete: Maltbot frontend ready"

#-------------------------------------------------------------------------------
# PHASE 4: DOCUMENTATION & ONE-CLICK LAUNCHER
#-------------------------------------------------------------------------------

print_header "PHASE 4: Documentation & One-Click Launcher"

# 4.1 Generate README documentation
print_step "Generating README_MALTBOT.md..."

cat << 'READMEEOF' > "$MALTBOT_DIR/README_MALTBOT.md"
# 🤖 Maltbot Intelligence Suite

## User Manual

Welcome to Maltbot, your private, local Multi-LLM chatbot powered by Ollama and running natively on Apple Silicon.

---

## 📋 Table of Contents

1. [Quick Start](#quick-start)
2. [Starting Maltbot](#starting-maltbot)
3. [Using the Interface](#using-the-interface)
4. [Available Models](#available-models)
5. [Troubleshooting](#troubleshooting)
6. [File Locations](#file-locations)
7. [Commands Reference](#commands-reference)

---

## 🚀 Quick Start

**Double-click `Start_Maltbot.command` on your Desktop** - that's it!

The app will:
1. Start the Ollama service
2. Activate the Python environment
3. Launch the Streamlit interface
4. Open your browser automatically

---

## 🎯 Starting Maltbot

### Option 1: Desktop Shortcut (Recommended)
- Double-click **Start_Maltbot.command** on your Desktop
- If macOS blocks it: Right-click → Open → Open

### Option 2: Manual Start
```bash
# Terminal commands
ollama serve &
source ~/.maltbot_env/venv/bin/activate
streamlit run ~/.maltbot_env/app.py
```

### Option 3: Run from Installation Directory
```bash
cd ~/.maltbot_env
source venv/bin/activate
streamlit run app.py
```

---

## 💬 Using the Interface

### Sidebar Controls
- **Model Selection**: Choose between llama3, mistral, or nomic-embed-text
- **Session Stats**: View message count and conversation history
- **Clear Chat**: Start a fresh conversation
- **Export Chat**: Download conversation as JSON

### Chat Area
- Type your message in the input box at the bottom
- Press Enter to send
- Responses stream in real-time
- Code blocks are syntax-highlighted

### Model Recommendations
| Task | Recommended Model |
|------|-------------------|
| Complex reasoning | llama3 |
| Quick questions | mistral |
| Document analysis | nomic-embed-text |

---

## 🤖 Available Models

### Llama 3 (8B)
- **Best for**: Complex reasoning, code generation, analysis
- **Speed**: Fast
- **Size**: ~4.7GB

### Mistral (7B)
- **Best for**: Quick responses, general tasks
- **Speed**: Very fast
- **Size**: ~4.1GB

### Nomic Embed Text
- **Best for**: Document embedding, semantic search, RAG
- **Speed**: Ultra fast
- **Size**: ~274MB

### Adding More Models
```bash
# Pull additional models
ollama pull codellama    # For coding
ollama pull llama2       # Previous generation
ollama pull phi          # Microsoft's small model
```

---

## 🔧 Troubleshooting

### "Ollama is not running"
```bash
# Start Ollama service
ollama serve

# Or restart it
pkill ollama && ollama serve &
```

### "No models found"
```bash
# List installed models
ollama list

# Re-pull models if missing
ollama pull llama3
ollama pull mistral
ollama pull nomic-embed-text
```

### Streamlit won't start
```bash
# Verify Python environment
source ~/.maltbot_env/venv/bin/activate
pip install --upgrade streamlit

# Check for port conflicts
lsof -i :8501
```

### App is slow
```bash
# Check system resources
top -l 1 | head -20

# Restart Ollama
pkill ollama
ollama serve &
```

### Permission denied on launcher
```bash
chmod +x ~/Desktop/Start_Maltbot.command
```

---

## 📁 File Locations

| Item | Location |
|------|----------|
| Application | `~/.maltbot_env/app.py` |
| Virtual Environment | `~/.maltbot_env/venv/` |
| Requirements | `~/.maltbot_env/requirements.txt` |
| This Manual | `~/.maltbot_env/README_MALTBOT.md` |
| Desktop Launcher | `~/Desktop/Start_Maltbot.command` |
| Installation Log | Check for `install_log_*.txt` in installation directory |
| Ollama Models | `~/.ollama/models/` |

---

## 📖 Commands Reference

### Ollama Commands
```bash
ollama serve          # Start Ollama service
ollama list           # List installed models
ollama pull <model>   # Download a model
ollama rm <model>     # Remove a model
ollama show <model>   # Show model info
ollama run <model>    # Run model in terminal
```

### Maltbot Commands
```bash
# Activate environment
source ~/.maltbot_env/venv/bin/activate

# Run the app
streamlit run ~/.maltbot_env/app.py

# Run on specific port
streamlit run ~/.maltbot_env/app.py --server.port 8502

# Deactivate environment
deactivate
```

### System Commands
```bash
# Check Ollama status
pgrep -x ollama && echo "Running" || echo "Stopped"

# Check disk usage by models
du -sh ~/.ollama/models/

# View installation log
cat install_log_*.txt
```

---

## 🔒 Privacy & Security

- **100% Local**: All processing happens on your Mac
- **No Internet Required**: Models run offline after download
- **No Data Collection**: Your conversations never leave your device
- **No API Keys**: No external services or subscriptions

---

## 🆘 Getting Help

1. Check this manual first
2. Review the installation log file
3. Search Ollama documentation: https://ollama.ai
4. Streamlit docs: https://docs.streamlit.io

---

*Generated by Maltbot Intelligence Suite Installer*
*Installation Date: $(date)*
READMEEOF

print_success "README_MALTBOT.md generated"

# 4.2 Create Desktop launcher
print_step "Creating Desktop launcher (Start_Maltbot.command)..."

DESKTOP_PATH="$HOME/Desktop"
LAUNCHER_PATH="$DESKTOP_PATH/Start_Maltbot.command"

cat << 'LAUNCHEREOF' > "$LAUNCHER_PATH"
#!/bin/bash
#===============================================================================
# Maltbot Intelligence Suite - One-Click Launcher
#===============================================================================

clear
echo "==============================================================================="
echo "  🤖 MALTBOT INTELLIGENCE SUITE"
echo "  Starting your private AI assistant..."
echo "==============================================================================="
echo ""

# Configuration
MALTBOT_DIR="$HOME/.maltbot_env"
APP_PATH="$MALTBOT_DIR/app.py"
VENV_PATH="$MALTBOT_DIR/venv/bin/activate"

# Color codes
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

print_status() {
    echo -e "${CYAN}[MALTBOT]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[✓]${NC} $1"
}

print_error() {
    echo -e "${RED}[✗]${NC} $1"
}

# Check if Maltbot is installed
if [ ! -d "$MALTBOT_DIR" ]; then
    print_error "Maltbot is not installed!"
    print_error "Please run setup_maltbot.sh first."
    echo ""
    read -p "Press Enter to close..."
    exit 1
fi

# Start Ollama if not running
print_status "Checking Ollama service..."
if ! pgrep -x "ollama" > /dev/null; then
    print_status "Starting Ollama service..."
    ollama serve &> /dev/null &
    sleep 3
fi

# Wait for Ollama API
print_status "Waiting for Ollama API..."
MAX_WAIT=30
WAITED=0
while ! curl -s http://localhost:11434/api/tags > /dev/null 2>&1; do
    sleep 1
    WAITED=$((WAITED + 1))
    if [ $WAITED -ge $MAX_WAIT ]; then
        print_error "Ollama failed to start. Please check manually."
        read -p "Press Enter to close..."
        exit 1
    fi
done
print_success "Ollama is ready"

# Activate virtual environment
print_status "Activating Python environment..."
source "$VENV_PATH"
print_success "Environment activated"

# Launch Streamlit
print_status "Launching Maltbot interface..."
echo ""
echo "==============================================================================="
echo "  Opening browser at: http://localhost:8501"
echo "  Press Ctrl+C in this window to stop the server"
echo "==============================================================================="
echo ""

# Open browser after a short delay
(sleep 2 && open http://localhost:8501) &

# Run Streamlit
streamlit run "$APP_PATH" \
    --server.headless true \
    --browser.gatherUsageStats false \
    --theme.base dark

# Cleanup message when stopped
echo ""
print_status "Maltbot has been stopped."
print_status "Close this window to exit."
read -p "Press Enter to close..."
LAUNCHEREOF

# Make launcher executable
chmod +x "$LAUNCHER_PATH"
print_success "Desktop launcher created: $LAUNCHER_PATH"

# 4.3 Copy README to current directory as well
cp "$MALTBOT_DIR/README_MALTBOT.md" "$(pwd)/README_MALTBOT.md"
print_success "README copied to installation directory"

# Remove installation marker - installation complete
rm -f "$MALTBOT_DIR/.installing"

echo ""
print_success "Phase 4 Complete: Documentation and launcher ready"

#-------------------------------------------------------------------------------
# INSTALLATION COMPLETE
#-------------------------------------------------------------------------------

print_header "INSTALLATION COMPLETE"

echo ""
echo "  🎉 Maltbot Intelligence Suite has been installed successfully!"
echo ""
echo "  ┌─────────────────────────────────────────────────────────────────────────┐"
echo "  │  QUICK START                                                            │"
echo "  ├─────────────────────────────────────────────────────────────────────────┤"
echo "  │                                                                         │"
echo "  │  Double-click 'Start_Maltbot.command' on your Desktop                   │"
echo "  │                                                                         │"
echo "  │  Or run manually:                                                       │"
echo "  │    source ~/.maltbot_env/venv/bin/activate                              │"
echo "  │    streamlit run ~/.maltbot_env/app.py                                  │"
echo "  │                                                                         │"
echo "  └─────────────────────────────────────────────────────────────────────────┘"
echo ""
echo "  📁 Installation Locations:"
echo "     • App Directory:    $MALTBOT_DIR"
echo "     • Desktop Launcher: $LAUNCHER_PATH"
echo "     • Installation Log: $LOG_FILE"
echo "     • User Manual:      $MALTBOT_DIR/README_MALTBOT.md"
echo ""
echo "  🤖 Installed Models:"
echo "     • llama3          (Primary reasoning)"
echo "     • mistral         (Fast inference)"
echo "     • nomic-embed-text (RAG embeddings)"
echo ""
echo "  📚 For detailed instructions, see: README_MALTBOT.md"
echo ""

# Ask if user wants to launch now
read -p "  Would you like to launch Maltbot now? (y/n): " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo ""
    echo "  Launching Maltbot..."
    open "$LAUNCHER_PATH"
fi

echo ""
echo "==============================================================================="
echo "  Thank you for installing Maltbot Intelligence Suite!"
echo "  Enjoy your private, local AI assistant. 🚀"
echo "==============================================================================="
