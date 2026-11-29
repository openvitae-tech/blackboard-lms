# frozen_string_literal: true

module ViewComponent
  module SidebarItemComponent
    def sidebar_item_component(label:, url:, icon_name:, active: false)
      render partial: 'view_components/sidebar_item_component/sidebar_item',
             locals: { label:, url:, icon_name:, active: }
    end
  end
end
