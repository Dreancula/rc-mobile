import 'package:hive/hive.dart';
import 'package:rc_mobile_v2/features/home/domain/models/order_model.dart';
import 'package:rc_mobile_v2/features/home/domain/models/product_model.dart';

class OrderModelAdapter extends TypeAdapter<OrderModel> {
  @override
  final int typeId = 1;

  @override
  OrderModel read(BinaryReader reader) {
    final fields = reader.readByte();
    final model = OrderModel(
      id: reader.readString(),
      orderNumber: fields >= 3 ? reader.readString() : 'RC-000',
      userId: reader.readString(),
      userName: reader.readString(),
      userAddress: reader.readString(),
      userPhone: reader.readString(),
      items: reader.readList().cast<ProductModel>(),
      totalPrice: reader.readDouble(),
      shippingCost: reader.readDouble(),
      actualShippingCost: fields >= 2 ? reader.readDouble() : 0,
      voucherDiscount: fields >= 2 ? reader.readDouble() : 0,
      walletDiscount: fields >= 2 ? reader.readDouble() : 0,
      status: OrderStatus.values[reader.readInt()],
      paymentMethod: PaymentMethod.values[reader.readInt()],
      paymentProof: reader.readString(),
      orderDate: DateTime.parse(reader.readString()),
      paymentDate: reader.readBool()
          ? DateTime.parse(reader.readString())
          : null,
      shippedDate: reader.readBool()
          ? DateTime.parse(reader.readString())
          : null,
      deliveredDate: reader.readBool()
          ? DateTime.parse(reader.readString())
          : null,
      courier: reader.readString(),
      courierService: reader.readString(),
      estimatedDelivery: reader.readString(),
      trackingNumber: fields >= 3 ? reader.readString() : null,
      qrToken: fields >= 4 && reader.readBool() ? reader.readString() : null,
      manualCode: fields >= 4 && reader.readBool() ? reader.readString() : null,
      isVerified: fields >= 4 ? reader.readBool() : false,
      verifiedAt: (fields >= 4 && reader.readBool())
          ? DateTime.parse(reader.readString())
          : null,
      warrantyExpiresAt: (fields >= 4 && reader.readBool())
          ? DateTime.parse(reader.readString())
          : null,
      returnStatus: fields >= 4 ? reader.readString() : 'none',
      returnReason: fields >= 4 && reader.readBool() ? reader.readString() : null,
      unboxingVideoUrl: fields >= 4 && reader.readBool() ? reader.readString() : null,
    );
    return model;
  }

  @override
  void write(BinaryWriter writer, OrderModel obj) {
    writer.writeByte(4);
    writer.writeString(obj.id);
    writer.writeString(obj.orderNumber);
    writer.writeString(obj.userId);
    writer.writeString(obj.userName);
    writer.writeString(obj.userAddress);
    writer.writeString(obj.userPhone);
    writer.writeList(obj.items);
    writer.writeDouble(obj.totalPrice);
    writer.writeDouble(obj.shippingCost);
    writer.writeDouble(obj.actualShippingCost);
    writer.writeDouble(obj.voucherDiscount);
    writer.writeDouble(obj.walletDiscount);
    writer.writeInt(obj.status.index);
    writer.writeInt(obj.paymentMethod.index);
    writer.writeString(obj.paymentProof ?? '');
    writer.writeString(obj.orderDate.toIso8601String());
    writer.writeBool(obj.paymentDate != null);
    if (obj.paymentDate != null) {
      writer.writeString(obj.paymentDate!.toIso8601String());
    }
    writer.writeBool(obj.shippedDate != null);
    if (obj.shippedDate != null) {
      writer.writeString(obj.shippedDate!.toIso8601String());
    }
    writer.writeBool(obj.deliveredDate != null);
    if (obj.deliveredDate != null) {
      writer.writeString(obj.deliveredDate!.toIso8601String());
    }
    writer.writeString(obj.courier ?? '');
    writer.writeString(obj.courierService ?? '');
    writer.writeString(obj.estimatedDelivery ?? '');
    writer.writeString(obj.trackingNumber ?? '');

    // Fields 4 (QR & Warranty)
    writer.writeBool(obj.qrToken != null);
    if (obj.qrToken != null) writer.writeString(obj.qrToken!);

    writer.writeBool(obj.manualCode != null);
    if (obj.manualCode != null) writer.writeString(obj.manualCode!);

    writer.writeBool(obj.isVerified);

    writer.writeBool(obj.verifiedAt != null);
    if (obj.verifiedAt != null) writer.writeString(obj.verifiedAt!.toIso8601String());

    writer.writeBool(obj.warrantyExpiresAt != null);
    if (obj.warrantyExpiresAt != null) {
      writer.writeString(obj.warrantyExpiresAt!.toIso8601String());
    }

    writer.writeString(obj.returnStatus);

    writer.writeBool(obj.returnReason != null);
    if (obj.returnReason != null) writer.writeString(obj.returnReason!);

    writer.writeBool(obj.unboxingVideoUrl != null);
    if (obj.unboxingVideoUrl != null) writer.writeString(obj.unboxingVideoUrl!);
  }
}
