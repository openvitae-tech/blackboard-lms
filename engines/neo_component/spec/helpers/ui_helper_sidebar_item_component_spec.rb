# frozen_string_literal: true

require_relative '../rails_helper'

RSpec.describe UiHelper, type: :helper do
  def render_item(**kwargs)
    defaults = { label: 'Courses', url: '/courses/manage', icon_name: 'book-open' }
    html = helper.sidebar_item_component(**defaults, **kwargs)
    Nokogiri::HTML::DocumentFragment.parse(html)
  end

  describe '#sidebar_item_component' do
    it 'renders a list item wrapper' do
      expect(render_item.at_css('li.side-bar-item')).to be_present
    end

    it 'links to the given url' do
      link = render_item(url: '/dashboards').at_css('a.side-bar-item-inner')
      expect(link['href']).to eq('/dashboards')
    end

    it 'renders the label' do
      expect(render_item(label: 'Dashboard').at_css('a span.main-text-lg-medium').text).to eq('Dashboard')
    end

    it 'renders the icon inside the link' do
      expect(render_item.at_css('a svg')).to be_present
    end

    it 'renders the active indicator bar' do
      expect(render_item.at_css('li > div.sidebar-indicator')).to be_present
    end

    it 'is not selected by default' do
      expect(render_item.at_css('li.item-selected')).to be_nil
    end

    it 'marks the item selected when active' do
      expect(render_item(active: true).at_css('li.item-selected')).to be_present
    end
  end
end
