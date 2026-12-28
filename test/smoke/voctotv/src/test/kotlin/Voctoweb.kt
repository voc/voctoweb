import com.apollographql.apollo.ApolloClient
import com.apollographql.apollo.network.okHttpClient
import de.justjanne.voctotv.voctoweb.api.VoctowebApi
import de.justjanne.voctotv.voctoweb.model.LectureModel
import kotlinx.coroutines.runBlocking
import kotlinx.serialization.json.Json
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import retrofit2.Retrofit
import retrofit2.converter.kotlinx.serialization.asConverterFactory
import java.time.Duration

/** The deployed instance under test, accessed the way the VoctoTV app does it. */
object Voctoweb {
    private val baseUrl =
        requireNotNull(System.getenv("VOCTOWEB_URL")?.ifBlank { null }) {
            "Set VOCTOWEB_URL to the instance to test, e.g. https://app.media.test.c3voc.de"
        }.trimEnd('/') + "/"

    // Staging can take well over ten seconds per request while its caches are cold.
    private val client =
        OkHttpClient
            .Builder()
            .readTimeout(Duration.ofSeconds(90))
            .callTimeout(Duration.ofSeconds(90))
            .build()

    // Same leniency as the app: new fields are fine, missing or retyped ones are not.
    private val json = Json { ignoreUnknownKeys = true }

    private val retrofit =
        Retrofit
            .Builder()
            .baseUrl(baseUrl)
            .addConverterFactory(json.asConverterFactory("application/json".toMediaType()))
            .client(client)
            .build()

    // Live streams come from streaming.media.ccc.de, so api.streaming is not tested here.
    val api: VoctowebApi = VoctowebApi.build(vod = retrofit, live = retrofit)

    val graphql: ApolloClient =
        ApolloClient
            .Builder()
            .serverUrl(baseUrl + "graphql")
            .okHttpClient(client)
            .build()

    /** Real data of the instance, so that the tests don't rely on specific talks. */
    val recentLectures: List<LectureModel> by lazy {
        runBlocking { api.lecture.listRecent().lectures }
    }

    val lecture: LectureModel by lazy {
        recentLectures.firstOrNull() ?: error("The instance has no released events")
    }
}
