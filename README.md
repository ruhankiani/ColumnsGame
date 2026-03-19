# Columns Game (MIPS Assembly)

A fully playable **Columns-style puzzle game built entirely in MIPS assembly**, featuring real-time gameplay, custom rendering, and low-level input handling.

---

## 🎮 Gameplay

- Blocks fall vertically in groups of three  
- Move left/right and rotate block order  
- Match **3+ blocks of the same color** (horizontal, vertical, diagonal) to clear them  
- Cleared blocks trigger gravity (chain reactions possible)  
- Game ends when blocks reach the top  

---

## ⚙️ Features

- Real-time game loop  
- Keyboard input handling  
- Match detection (horizontal, vertical, diagonal)  
- Gravity + cascading mechanics  
- Score tracking and game-over system  
- Bitmap-based rendering (entire UI + board)  
- Background music using low-level syscalls  

---

## 🧱 Technical Overview

Built completely in **MIPS assembly (no game engine or libraries)**.

### Core Systems

- **Game Loop** – updates state + renders each frame  
- **Rendering** – draws directly to bitmap memory (board, UI, menus)  
- **Input System** – keyboard polling via memory-mapped I/O  
- **Physics & Logic** – collision detection, gravity, piece spawning  

---

## 🧩 Match Detection

Detects matches of 3+ blocks in:
- Horizontal  
- Vertical  
- Diagonal  

Matched blocks are cleared, then gravity updates the board.

---

## 🎵 Audio

- Background music via syscall-based sound  
- Multiple tones for simple layered audio  

---

## 🕹️ Controls

- Move Left: A / ←  
- Move Right: D / →  
- Rotate: W / ↑  
- Quit: Q  

---

## 🛠️ Requirements

- MARS or SPIM (MIPS simulator)  
- Bitmap display enabled  
- Keyboard input enabled  

---

## ▶️ How to Run

1. Open in MARS  
2. Enable Bitmap Display + Keyboard Input  
3. Assemble and run  

---

## 🚀 Key Takeaways

- Built a full game in low-level assembly  
- Implemented rendering, input, and game logic from scratch  
- Gained experience with memory, real-time systems, and game loops  
