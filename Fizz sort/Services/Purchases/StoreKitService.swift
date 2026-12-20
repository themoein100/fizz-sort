//
//  StoreKitService.swift
//  Fizz sort
//
//  Created by Moein on 06/09/2026.
//

import Foundation
import StoreKit
import Combine

/// StoreKit 2 manager for In-App Purchases: Coin packs, No-Ads, and Entitlements.
@MainActor
final class StoreKitService: ObservableObject {
    static let shared = StoreKitService()

    static let didUpdateProductsNotification = Notification.Name("fizz.storekit.didUpdateProducts")
    static let didCompletePurchaseNotification = Notification.Name("fizz.storekit.didCompletePurchase")

    enum ProductID {
        static let coins100  = "com.FizSort.Fizzsort.coins100"
        static let coins500  = "com.FizSort.Fizzsort.coins500"
        static let coins1500 = "com.FizSort.Fizzsort.coins1500"
        static let noAds     = "com.FizSort.Fizzsort.noads"

        static let all: Set<String> = [coins100, coins500, coins1500, noAds]
    }

    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoading: Bool = false
    @Published private(set) var isNoAdsPurchased: Bool = false {
        didSet {
            UserDefaults.standard.set(isNoAdsPurchased, forKey: "fizz.iap.noAdsPurchased")
        }
    }

    private var updateListenerTask: Task<Void, Never>?

    private init() {
        isNoAdsPurchased = UserDefaults.standard.bool(forKey: "fizz.iap.noAdsPurchased")
        updateListenerTask = listenForTransactions()
        Task {
            await fetchProducts()
            await checkCurrentEntitlements()
        }
    }

    deinit {
        updateListenerTask?.cancel()
    }

    // MARK: - Transaction Listener

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                do {
                    let transaction = try self.checkVerified(result)
                    if await self.handle(transaction: transaction) {
                        await transaction.finish()
                    } else {
                        Logger.shared.w("StoreKit", "Unrecognized product transaction left unfinished: \(transaction.productID)")
                    }
                } catch {
                    Logger.shared.w("StoreKit", "Transaction verification failed: \(error)")
                }
            }
        }
    }

    // MARK: - Fetch Products

    func fetchProducts() async {
        isLoading = true
        do {
            let storeProducts = try await Product.products(for: ProductID.all)
            self.products = storeProducts.sorted { $0.price < $1.price }
            self.isLoading = false
            NotificationCenter.default.post(name: Self.didUpdateProductsNotification, object: self)
        } catch {
            Logger.shared.w("StoreKit", "Failed to fetch products: \(error)")
            self.isLoading = false
        }
    }

    // MARK: - Purchasing

    func purchase(_ product: Product) async throws -> Bool {
        let result = try await product.purchase()

        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            guard await handle(transaction: transaction) else {
                throw StoreKitError.unknownProduct
            }
            await transaction.finish()
            GameAnalytics.shared.purchaseCompleted(transaction)
            NotificationCenter.default.post(name: Self.didCompletePurchaseNotification, object: product)
            return true

        case .userCancelled:
            return false

        case .pending:
            return false

        @unknown default:
            return false
        }
    }

    // MARK: - Restore Purchases

    func restorePurchases() async throws {
        try await AppStore.sync()
        await checkCurrentEntitlements()
    }

    private func checkCurrentEntitlements() async {
        var hasNoAds = false
        for await result in Transaction.currentEntitlements {
            if let transaction = try? checkVerified(result) {
                if transaction.productID == ProductID.noAds && transaction.revocationDate == nil {
                    hasNoAds = true
                }
            }
        }
        self.isNoAdsPurchased = hasNoAds
    }

    // MARK: - Verification & Fulfillment

    private nonisolated func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified(_, let error):
            throw error
        case .verified(let safe):
            return safe
        }
    }

    private func handle(transaction: Transaction) async -> Bool {
        switch transaction.productID {
        case ProductID.coins100:
            _ = EconomyStore.shared.applyCoinPurchase(transactionID: transaction.id, amount: 100)
        case ProductID.coins500:
            _ = EconomyStore.shared.applyCoinPurchase(transactionID: transaction.id, amount: 500)
        case ProductID.coins1500:
            _ = EconomyStore.shared.applyCoinPurchase(transactionID: transaction.id, amount: 1500)
        case ProductID.noAds:
            isNoAdsPurchased = transaction.revocationDate == nil
        default:
            return false
        }
        return true
    }

    private enum StoreKitError: Error {
        case unknownProduct
    }
}
