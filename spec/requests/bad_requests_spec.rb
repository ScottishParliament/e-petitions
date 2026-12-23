require 'rails_helper'

RSpec.describe 'Requests containing invalid characters are rejected', type: :request, show_exceptions: true do
  it 'returns 400 for a parameter containing a null byte' do
    get "/petitions", params: { q: "bad\u0000request" }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a parameter containing a null byte in an array' do
    get "/petitions", params: { q: ["bad\u0000request"] }
    expect(response.status).to eq 400
  end

  it 'returns 400 for a parameter containing a null byte in a hash' do
    get "/petitions", params: { q: { key: "bad\u0000request" } }
    expect(response.status).to eq 400
  end

  it 'returns 404 for an admin route spoofing the moderation host with X-Forwarded-Host' do
    get "/admin/status.json", headers: { "X-Forwarded-Host" => "moderate.petitions.parliament.scot" }
    expect(response.status).to eq 404
  end

  it 'returns 404 for an admin route spoofing the moderation host with Forwarded' do
    get "/admin/status.json", headers: { "Forwarded" => "host=moderate.petitions.parliament.scot" }
    expect(response.status).to eq 404
  end

  it 'returns 200 for a public route with a spoofed X-Forwarded-Host' do
    get "/petitions", headers: { "X-Forwarded-Host" => "evil.example.com" }
    expect(response.status).to eq 200
  end

  it 'returns 200 for a Forwarded header that disagrees with X-Forwarded-For' do
    get "/petitions", headers: { "Forwarded" => "for=1.2.3.4", "X-Forwarded-For" => "5.6.7.8" }
    expect(response.status).to eq 200
  end

  context "when signing a petition" do
    let!(:petition) { FactoryBot.create(:open_petition) }

    it 'returns 400 when confirming a signature with parameters that are not a hash' do
      post "/petitions/#{petition.to_param}/signatures/new", params: { signature: "invalid" }
      expect(response.status).to eq 400
    end

    it 'returns 400 when creating a signature with parameters that are not a hash' do
      post "/petitions/#{petition.to_param}/signatures", params: { signature: "invalid" }
      expect(response.status).to eq 400
    end
  end

  context "when feedback is enabled" do
    it 'returns 400 when sending feedback with parameters that are not a hash' do
      post "/feedback", params: { feedback: "invalid" }
      expect(response.status).to eq 400
    end
  end

  context "when logged in as an admin" do
    let(:user_attributes) do
      {
        first_name: "System",
        last_name: "Administrator",
        email: "admin@petition.parliament.uk",
        password: "L3tme1n!",
        password_confirmation: "L3tme1n!"
      }
    end

    let(:login_params) do
      { email: "admin@petition.parliament.uk", password: "L3tme1n!" }
    end

    let!(:user) { FactoryBot.create(:sysadmin_user, user_attributes) }

    before do
      host! "moderate.petitions.parliament.scot"
      https!

      post "/admin/user_sessions", params: { admin_user_session: login_params }
    end

    context "and uploading a debate outcome image" do
      let!(:petition) { FactoryBot.create(:debated_petition) }
      let!(:image) { fixture_file_upload('debate_outcome/blank_image-2x.jpg') }

      it 'does not return 400 for an image containing null bytes' do
        patch "/admin/petitions/#{petition.id}/debate-outcome", params: { debate_outcome: { image: image } }
        expect(response.status).to eq 302
      end
    end
  end
end
