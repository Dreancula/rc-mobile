import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/hive_db.dart';
import '../../features/home/domain/models/category_model.dart';
import '../../features/home/domain/models/product_model.dart';
import '../../features/home/domain/models/order_model.dart';

class SupabaseService {
  static const String supabaseUrl = 'https://auyclavwhmlpwbixgrrs.supabase.co';
  static const String supabaseAnonKey =
      'sb_publishable_s6udbVaN5Hh4QrHvGiOuog_gNxAMWbL';

  /// Initialize Supabase
  static Future<void> init() async {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        anonKey: supabaseAnonKey,
      );
      debugPrint('✅ Supabase initialized successfully!');
    } catch (e) {
      debugPrint('⚠️ Error initializing Supabase: $e');
    }
  }

  /// Direct client getter
  static SupabaseClient get client => Supabase.instance.client;

  // ==================== CATEGORIES ====================

  /// Fetch all categories from Supabase
  static Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await client
          .from('categories')
          .select()
          .order('name', ascending: true);
      return (response as List)
          .map((item) => CategoryModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('⚠️ Failed to fetch categories from Supabase: $e');
      return [];
    }
  }

  // ==================== PRODUCTS ====================

  /// Fetch all active products from Supabase
  static Future<List<ProductModel>> getActiveProducts() async {
    try {
      final response = await client
          .from('products')
          .select()
          .eq('is_active', true)
          .order('name', ascending: true);
      return (response as List)
          .map((item) => ProductModel.fromMap(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('⚠️ Failed to fetch products from Supabase: $e');
      return [];
    }
  }

  /// Insert or update product to Supabase
  static Future<bool> upsertProduct(ProductModel product) async {
    try {
      await client.from('products').upsert(product.toSupabaseMap());
      return true;
    } catch (e) {
      debugPrint('⚠️ Failed to upsert product in Supabase: $e');
      return false;
    }
  }

  /// Delete product from Supabase
  static Future<bool> deleteProduct(String productId) async {
    try {
      await client.from('products').delete().eq('id', productId);
      return true;
    } catch (e) {
      debugPrint('⚠️ Failed to delete product from Supabase: $e');
      return false;
    }
  }

  // ==================== ORDERS ====================

  /// Fetch all orders from Supabase
  static Future<List<OrderModel>> getOrders() async {
    try {
      final response = await client
          .from('orders')
          .select()
          .order('order_date', ascending: false);
      return (response as List)
          .map((e) => OrderModel.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (e) {
      debugPrint('⚠️ Failed to fetch orders from Supabase: $e');
      return [];
    }
  }

  /// Insert or update order in Supabase
  static Future<bool> upsertOrder(OrderModel order) async {
    try {
      await client.from('orders').upsert(order.toSupabaseMap());
      return true;
    } catch (e) {
      debugPrint('⚠️ Failed to upsert order in Supabase: $e');
      return false;
    }
  }

  // ==================== SEED & SYNC ====================

  /// Sinkronisasi otomatis: Jika Supabase masih kosong, upload data dari Hive ke Supabase.
  /// Jika Supabase sudah ada data, download dan update cache lokal Hive.
  static Future<void> syncWithHive() async {
    try {
      debugPrint('🔄 Checking Supabase & Hive synchronization...');
      final remoteCats = await getCategories();

      // 1. Sync Categories
      if (remoteCats.isEmpty) {
        // Upload local categories to Supabase
        final localCats = HiveDb.instance.getCategories();
        if (localCats.isNotEmpty) {
          debugPrint('📤 Seeding ${localCats.length} categories to Supabase...');
          for (final cat in localCats) {
            await client.from('categories').upsert(cat.toSupabaseMap());
          }
        }
      } else {
        // Update local Hive with Supabase categories
        for (final cat in remoteCats) {
          await HiveDb.instance.categoriesBox.put(cat.id, cat);
        }
      }

      // 2. Sync Products
      final remoteProducts = await getActiveProducts();
      if (remoteProducts.isEmpty) {
        // Upload local products to Supabase
        final localProducts = HiveDb.instance.getProducts();
        if (localProducts.isNotEmpty) {
          debugPrint('📤 Seeding ${localProducts.length} products to Supabase...');
          for (final prod in localProducts) {
            await client.from('products').upsert(prod.toSupabaseMap());
          }
        }
      } else {
        // Update local Hive with Supabase products
        for (final prod in remoteProducts) {
          await HiveDb.instance.productsBox.put(prod.id, prod);
        }
      }

      // 3. Sync Orders (Two-way merge: push seeded/local orders to Supabase & pull remote orders)
      final remoteOrders = await getOrders();
      final remoteOrderIds = remoteOrders.map((o) => o.id).toSet();
      final localOrders = HiveDb.instance.getOrders();

      for (final ord in localOrders) {
        if (!remoteOrderIds.contains(ord.id)) {
          await upsertOrder(ord);
        }
      }

      for (final rOrd in remoteOrders) {
        if (!HiveDb.instance.ordersBox.containsKey(rOrd.id)) {
          await HiveDb.instance.ordersBox.put(rOrd.id, rOrd);
        }
      }

      debugPrint('✅ Supabase & Hive sync completed successfully!');
    } catch (e) {
      debugPrint('⚠️ Error during syncWithHive: $e');
    }
  }
}
