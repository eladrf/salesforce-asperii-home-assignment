/**
 * Callout mock for the Dog API. Returns a small two page data set, or an error status.
 */
@IsTest
public class DogApiMock implements HttpCalloutMock {
    public static final String AFFENPINSCHER_ID = '036feed0-da8a-42c9-ab9a-57449b530b13';
    public static final String AKITA_ID = 'dd9362cc-52e0-462d-b856-fccdcf24b140';

    private final Integer statusCode;

    public DogApiMock() {
        this(200);
    }

    public DogApiMock(Integer statusCode) {
        this.statusCode = statusCode;
    }

    public HttpResponse respond(HttpRequest request) {
        HttpResponse response = new HttpResponse();
        response.setHeader('Content-Type', 'application/json');
        response.setStatusCode(statusCode);
        if (statusCode == 200) {
            Boolean secondPage = request.getEndpoint().endsWith('=2');
            response.setBody(secondPage ? lastPageBody() : firstPageBody());
        } else {
            response.setBody('{"errors":[{"title":"Server error"}]}');
        }
        return response;
    }

    private static String firstPageBody() {
        return '{"data":['
            + breedJson(AFFENPINSCHER_ID, 'Affenpinscher', '{"min":14,"max":16}', '{"min":4,"max":6}', '{"min":4,"max":5}', true)
            + ','
            + breedJson(AKITA_ID, 'Akita', '{"min":10,"max":13}', '{"min":45,"max":59}', '{"max":45}', false)
            + '],"meta":{"pagination":{"current":1,"next":2,"last":2,"records":3}}}';
    }

    private static String lastPageBody() {
        return '{"data":['
            + breedJson('5f2a4b33-1c11-4b6e-9a7e-0c6d7c1d2e3f', 'Basenji', '{}', '{}', '{}', false)
            + '],"meta":{"pagination":{"current":2,"first":1,"prev":1,"records":3}}}';
    }

    private static String breedJson(
        String id,
        String name,
        String life,
        String maleWeight,
        String femaleWeight,
        Boolean hypoallergenic
    ) {
        return '{"id":"' + id + '","type":"breed","attributes":{"name":"' + name
            + '","description":"' + name + ' description","life":' + life
            + ',"male_weight":' + maleWeight + ',"female_weight":' + femaleWeight
            + ',"hypoallergenic":' + hypoallergenic + '}}';
    }
}