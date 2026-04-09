class ShopMailer < ApplicationMailer
  def approved(shop)
    @shop = shop
    @owner = shop.users.find_by(role: :owner)

    mail(
      to: @owner.email,
      subject: "Sua loja foi aprovada! - Versa Delivery"
    )
  end
end
