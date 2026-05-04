//
//  ContentView.swift
//  runner01
//
//  Created by tsen on 2026/5/4.
//

import SwiftUI

struct ContentView: View {
    private let gravity: CGFloat = 1_700
    private let jumpVelocity: CGFloat = 760
    private let obstacleSpeed: CGFloat = 320
    private let obstacleSpawnInterval: TimeInterval = 1.2
    private let groundHeight: CGFloat = 110
    private let heroSize = CGSize(width: 44, height: 56)
    private let frameInterval: Duration = .milliseconds(8)

    @State private var sceneSize: CGSize = .zero
    @State private var heroY: CGFloat = 0
    @State private var heroVelocity: CGFloat = 0
    @State private var isRunning = false
    @State private var gameOver = false
    @State private var score = 0
    @State private var bestScore = 0
    @State private var obstacles: [Obstacle] = []
    @State private var gameTask: Task<Void, Never>?
    @State private var scoreTask: Task<Void, Never>?
    @State private var spawnTask: Task<Void, Never>?
    @FocusState private var gameHasFocus: Bool

    private var gameAreaHeight: CGFloat {
        max(320, sceneSize.height * 0.62)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                background

                VStack(spacing: 0) {
                    header
                    Spacer(minLength: 0)
                    gameScene
                    footer
                }

                if !isRunning {
                    overlayCard(
                        title: gameOver ? "撞到了" : "城市跑酷",
                        message: gameOver ? "按空白鍵或點擊重新開始" : "按空白鍵跳躍，閃過路障",
                        buttonTitle: gameOver ? "重新開始" : "開始遊戲",
                        action: startGame
                    )
                }
            }
            .contentShape(Rectangle())
            .focusable()
            .focused($gameHasFocus)
            .onKeyPress(.space) {
                handleJumpInput()
                return .handled
            }
            .onTapGesture {
                handleJumpInput()
            }
            .onAppear {
                updateSceneSize(proxy.size)
                gameHasFocus = true
            }
            .onChange(of: proxy.size) { _, newSize in
                updateSceneSize(newSize)
            }
            .onDisappear {
                stopTasks()
            }
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 0.58, green: 0.84, blue: 0.97),
                Color(red: 0.95, green: 0.75, blue: 0.53)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .overlay(alignment: .topLeading) {
            Circle()
                .fill(.white.opacity(0.35))
                .frame(width: 220, height: 220)
                .blur(radius: 8)
                .offset(x: -60, y: -40)
        }
        .overlay(alignment: .bottomTrailing) {
            Circle()
                .fill(Color(red: 0.96, green: 0.45, blue: 0.25).opacity(0.18))
                .frame(width: 260, height: 260)
                .blur(radius: 12)
                .offset(x: 60, y: 80)
        }
    }

    private var header: some View {
        HStack {
            scoreBadge(title: "分數", value: "\(score)")
            Spacer()
            scoreBadge(title: "最高", value: "\(bestScore)")
        }
        .padding(.horizontal, 20)
        .padding(.top, 20)
    }

    private var footer: some View {
        VStack(spacing: 8) {
            Text(isRunning ? "按空白鍵跳躍" : "避開障礙物，撐越久分數越高")
                .font(.headline)
                .foregroundStyle(Color.white.opacity(0.92))

            Text("角色會自動向前衝刺，點擊也能跳")
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.75))
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 24)
    }

    private var gameScene: some View {
        ZStack(alignment: .bottomLeading) {
            cityBackdrop

            ground

            ForEach(obstacles) { obstacle in
                obstacleView(for: obstacle)
                    .position(
                        x: obstacle.x,
                        y: gameAreaHeight - groundHeight - obstacle.height / 2
                    )
            }

            hero
                .position(
                    x: 88,
                    y: gameAreaHeight - groundHeight - heroSize.height / 2 - heroY
                )
        }
        .frame(maxWidth: .infinity)
        .frame(height: gameAreaHeight)
        .clipped()
    }

    private var cityBackdrop: some View {
        HStack(alignment: .bottom, spacing: 12) {
            ForEach(0..<10, id: \.self) { index in
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.black.opacity(index.isMultiple(of: 2) ? 0.14 : 0.22))
                    .frame(width: 26, height: CGFloat(90 + (index % 4) * 34))
                    .overlay(alignment: .topLeading) {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(0..<3, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: 2)
                                    .fill(Color.white.opacity(0.22))
                                    .frame(width: 8, height: 8)
                            }
                        }
                        .padding(6)
                    }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .padding(.horizontal, 10)
        .padding(.bottom, groundHeight + 16)
    }

    private var ground: some View {
        ZStack(alignment: .top) {
            Rectangle()
                .fill(Color(red: 0.22, green: 0.25, blue: 0.34))
                .frame(height: groundHeight)

            Rectangle()
                .fill(Color.white.opacity(0.14))
                .frame(height: 6)
        }
        .frame(maxWidth: .infinity, alignment: .bottom)
    }

    private var hero: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 0.99, green: 0.86, blue: 0.20))
                .frame(width: heroSize.width, height: heroSize.height)

            VStack(spacing: 6) {
                Capsule()
                    .fill(Color.black.opacity(0.8))
                    .frame(width: 20, height: 6)
                HStack(spacing: 10) {
                    Circle()
                        .fill(Color.black.opacity(0.85))
                        .frame(width: 5, height: 5)
                    Circle()
                        .fill(Color.black.opacity(0.85))
                        .frame(width: 5, height: 5)
                }
            }
        }
        .overlay(alignment: .bottom) {
            HStack(spacing: 10) {
                Capsule().frame(width: 4, height: 14)
                Capsule().frame(width: 4, height: 14)
            }
            .foregroundStyle(Color.black.opacity(0.75))
            .offset(y: 10)
        }
        .shadow(color: .black.opacity(0.18), radius: 14, y: 8)
    }

    private func obstacleView(for obstacle: Obstacle) -> some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.95, green: 0.35, blue: 0.25),
                        Color(red: 0.72, green: 0.10, blue: 0.13)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: obstacle.width, height: obstacle.height)
            .overlay(alignment: .top) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.white.opacity(0.22))
                    .frame(width: obstacle.width * 0.6, height: 6)
                    .padding(.top, 8)
            }
            .shadow(color: .black.opacity(0.15), radius: 10, y: 6)
    }

    private func scoreBadge(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(Color.white.opacity(0.7))
            Text(value)
                .font(.system(size: 28, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.black.opacity(0.18), in: RoundedRectangle(cornerRadius: 18))
    }

    private func overlayCard(
        title: String,
        message: String,
        buttonTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 18) {
            Text(title)
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(.white)

            Text(message)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.white.opacity(0.82))

            Button(buttonTitle, action: action)
                .font(.headline)
                .foregroundStyle(Color(red: 0.16, green: 0.18, blue: 0.26))
                .padding(.horizontal, 26)
                .padding(.vertical, 14)
                .background(Color.white, in: Capsule())
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 30)
        .background(.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 28))
        .padding(24)
    }

    private func updateSceneSize(_ newSize: CGSize) {
        sceneSize = newSize
    }

    private func startGame() {
        stopTasks()
        heroY = 0
        heroVelocity = 0
        score = 0
        obstacles = []
        isRunning = true
        gameOver = false
        gameHasFocus = true

        startLoops()
    }

    private func handleJumpInput() {
        gameHasFocus = true

        if isRunning {
            jump()
        } else {
            startGame()
        }
    }

    private func jump() {
        guard isRunning else { return }

        // Allow double-jumps only near the ground to keep the controls forgiving.
        if heroY < 12 {
            heroVelocity = jumpVelocity
        }
    }

    private func startLoops() {
        gameTask = Task {
            var previous = ContinuousClock.now

            while !Task.isCancelled {
                try? await Task.sleep(for: frameInterval)
                let current = ContinuousClock.now
                let delta = previous.duration(to: current).timeInterval
                previous = current
                await MainActor.run {
                    updateGame(deltaTime: delta)
                }
            }
        }

        scoreTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                await MainActor.run {
                    guard isRunning else { return }
                    score += 1
                    bestScore = max(bestScore, score)
                }
            }
        }

        spawnTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(obstacleSpawnInterval))
                await MainActor.run {
                    guard isRunning else { return }
                    spawnObstacle()
                }
            }
        }
    }

    private func stopTasks() {
        gameTask?.cancel()
        scoreTask?.cancel()
        spawnTask?.cancel()
        gameTask = nil
        scoreTask = nil
        spawnTask = nil
    }

    private func updateGame(deltaTime: TimeInterval) {
        guard isRunning else { return }

        let delta = CGFloat(deltaTime)
        heroVelocity -= gravity * delta
        heroY += heroVelocity * delta

        if heroY < 0 {
            heroY = 0
            heroVelocity = 0
        }

        for index in obstacles.indices {
            obstacles[index].x -= obstacleSpeed * delta
        }

        obstacles.removeAll { $0.x + $0.width / 2 < -20 }

        if hasCollision() {
            finishGame()
        }
    }

    private func spawnObstacle() {
        let height = CGFloat.random(in: 46...88)
        let width = CGFloat.random(in: 28...42)
        obstacles.append(
            Obstacle(
                x: sceneSize.width + width,
                width: width,
                height: height
            )
        )
    }

    private func hasCollision() -> Bool {
        let heroFrame = CGRect(
            x: 88 - heroSize.width / 2 + 4,
            y: gameAreaHeight - groundHeight - heroSize.height - heroY + 8,
            width: heroSize.width - 8,
            height: heroSize.height - 10
        )

        return obstacles.contains { obstacle in
            let obstacleFrame = CGRect(
                x: obstacle.x - obstacle.width / 2,
                y: gameAreaHeight - groundHeight - obstacle.height,
                width: obstacle.width,
                height: obstacle.height
            )

            return heroFrame.intersects(obstacleFrame)
        }
    }

    private func finishGame() {
        isRunning = false
        gameOver = true
        bestScore = max(bestScore, score)
        stopTasks()
    }
}

private struct Obstacle: Identifiable {
    let id = UUID()
    var x: CGFloat
    let width: CGFloat
    let height: CGFloat
}

private extension Duration {
    var timeInterval: TimeInterval {
        TimeInterval(components.seconds) + TimeInterval(components.attoseconds) / 1_000_000_000_000_000_000
    }
}

#Preview {
    ContentView()
}
