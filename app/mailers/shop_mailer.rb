class ShopMailer < ApplicationMailer
  def approved(shop)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)

    mail(
      to: @owner.email,
      subject: "Sua loja foi aprovada! - Versa Delivery"
    )
  end

  def pix_key_otp(shop, otp_code)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)
    @otp_code = otp_code

    mail(
      to: @owner.email,
      subject: "Código de verificação para chave PIX - Versa Delivery"
    )
  end
end
